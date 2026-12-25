# The only path that changes the system: build a plan, preview it, then run it.
Set-StrictMode -Version 2.0
Import-Module (Join-Path $PSScriptRoot '..\Core\Result.psm1')
Import-Module (Join-Path $PSScriptRoot '..\Core\Elevation.psm1')
Import-Module (Join-Path $PSScriptRoot '..\Core\Security.psm1')
Import-Module (Join-Path $PSScriptRoot '..\Core\History.psm1')
Import-Module (Join-Path $PSScriptRoot '..\Providers\Tool.psm1')
Import-Module (Join-Path $PSScriptRoot '..\Inventory\Inventory.psm1')
Import-Module (Join-Path $PSScriptRoot '..\Install\Inf.psm1')
Import-Module (Join-Path $PSScriptRoot '..\Backup\Manifest.psm1')
Import-Module (Join-Path $PSScriptRoot '..\Backup\Backup.psm1')

function Get-TextHash([string]$Text) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try { -join ($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($Text))[0..7] | ForEach-Object { $_.ToString('x2') }) }
    finally { $sha.Dispose() }
}

function New-Plan($Context, [string]$Type, [hashtable]$Parameters, [object[]]$Items) {
    $warnings = @()
    if ($Context.Elevated -and (Test-WdtUserWritable -Path $Context.AppRoot)) {
        $warnings += "The program folder can be changed by ordinary users. Install under Program Files before running as administrator."
    }
    $canonical = $Type + '|' + (($Items | ForEach-Object { ($_.Command -join ' ') + '#' + $_.Risk + '#' + $_.Fingerprint }) -join '|')
    [pscustomobject]@{ Type = $Type; Id = Get-TextHash $canonical; Parameters = $Parameters; Items = $Items; Warnings = $warnings }
}

function New-Item-Record($Target, $Label, [string[]]$Command, $Risk, $Reason, $Fingerprint) {
    [pscustomobject]@{ Target = $Target; Label = $Label; Command = $Command; Risk = $Risk; Reason = $Reason; Fingerprint = $Fingerprint }
}

function New-WdtCleanupPlan {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Context, [Parameter(Mandatory = $true)][string[]]$PublishedName)
    $snapshot = Get-WdtInventory -Context $Context
    if (-not $snapshot.LinksAvailable) { return New-WdtResult -Code 10 -Message 'Cleanup is disabled: device associations could not be read.' }
    $items = @()
    foreach ($name in ($PublishedName | Sort-Object -Unique)) {
        $package = @($snapshot.Packages | Where-Object { $_.PublishedName -eq $name })
        if (-not $package.Count) { return New-WdtResult -Code 4 -Message "Package '$name' was not found." }
        $p = $package[0]
        if ($p.Risk -ne 'SAFE' -and $p.Risk -ne 'CAUTION') { return New-WdtResult -Code 5 -Message "$name is protected: $($p.RiskReason)." }
        $fingerprint = '{0}|{1}|{2}' -f (Get-WdtPackageKey $p), $p.Risk, (($p.DeviceIds | Sort-Object) -join ',')
        $items += New-Item-Record $p.PublishedName $p.OriginalName @('/delete-driver', $p.PublishedName) $p.Risk $p.RiskReason $fingerprint
    }
    New-WdtResult -Data (New-Plan $Context 'Cleanup' @{ PublishedName = $PublishedName } $items)
}

# Holds every file of a package open so that nobody can change it.
function Lock-Package([string]$InfPath) {
    $streams = New-Object Collections.ArrayList
    try {
        foreach ($file in (Get-WdtPackageFile -InfPath $InfPath)) {
            [void]$streams.Add([IO.File]::Open($file, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read))
        }
    } catch {
        foreach ($stream in $streams) { $stream.Dispose() }
        throw
    }
    , $streams
}

function New-InstallItem([string]$InfPath, [bool]$Install) {
    # Signature and fingerprint must describe the same bytes.
    $streams = Lock-Package $InfPath
    try {
        $info = Get-WdtInfInfo -Path $InfPath
        $command = @('/add-driver', $info.Path)
        if ($Install) { $command += '/install' }
        $risk = 'SAFE'; $reason = 'Signed catalog'
        if ($info.Signature -ne 'Valid') { $risk = 'CAUTION'; $reason = "Signature: $($info.Signature)" }
        $hash = Get-WdtPackageFingerprint -InfPath $info.Path
        New-Item-Record $info.Path "$($info.Name) $($info.Provider) $($info.Version)" $command $risk $reason $hash
    } finally {
        foreach ($stream in $streams) { $stream.Dispose() }
    }
}

function New-WdtInstallPlan {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Context, [Parameter(Mandatory = $true)][string[]]$Path, [switch]$Recurse, [switch]$Install)
    $infs = @($Path | ForEach-Object { Find-WdtInf -Path $_ -Recurse:$Recurse } | Sort-Object -Unique)
    if (-not $infs.Count) { return New-WdtResult -Code 4 -Message 'No INF file was found.' }
    try { $items = @($infs | ForEach-Object { New-InstallItem $_ $Install.IsPresent }) }
    catch { return New-WdtResult -Code 5 -Message $_.Exception.Message }
    New-WdtResult -Data (New-Plan $Context 'Install' @{ Path = $infs; Install = $Install.IsPresent } $items)
}

function New-WdtRestorePlan {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Context, [Parameter(Mandatory = $true)][string]$BackupId, [string[]]$Folder, [switch]$Install)
    if ($BackupId -notmatch '^\d{8}-\d{6}-[0-9a-f]{4}$') { return New-WdtResult -Code 2 -Message "'$BackupId' is not a backup ID." }
    $path = Join-Path $Context.BackupRoot $BackupId
    if (-not (Test-Path -LiteralPath $path)) { return New-WdtResult -Code 4 -Message "Backup '$BackupId' was not found." }
    $check = Test-WdtBackup -Path $path
    if (-not $check.Success) { return New-WdtResult -Code 8 -Message $check.Message }
    $packages = @((Read-WdtManifest $path).packages)
    if ($Folder) {
        $packages = @($packages | Where-Object { $Folder -contains $_.folder -or $Folder -contains $_.publishedName })
        if (-not $packages.Count) { return New-WdtResult -Code 4 -Message 'The selected packages are not in this backup.' }
    }
    try {
        $items = @($packages | ForEach-Object {
                $directory = Join-Path $path $_.folder
                foreach ($inf in (Find-WdtInf -Path $directory)) { New-InstallItem $inf $Install.IsPresent }
            })
    } catch { return New-WdtResult -Code 5 -Message $_.Exception.Message }
    # A backup that others could have edited is only as good as where it came from.
    # Checked without elevation too, so the preview and the elevated run show the same risk.
    $everything = @($Context.BackupRoot, $path) + @(Get-ChildItem -LiteralPath $path -Recurse -Force | ForEach-Object FullName)
    if (@($everything | Where-Object { -not (Test-WdtTrustedPath -Path $_) }).Count) {
        foreach ($item in $items) {
            $item.Risk = 'CAUTION'
            $item.Reason = "Ordinary users can change this backup; restore it only if you know where it came from. $($item.Reason)"
        }
    }
    New-WdtResult -Data (New-Plan $Context 'Restore' @{ BackupId = $BackupId; Folder = $Folder; Install = $Install.IsPresent } $items)
}

function Get-FreshPlan($Context, $Plan) {
    $p = $Plan.Parameters
    switch ($Plan.Type) {
        'Cleanup' { New-WdtCleanupPlan -Context $Context -PublishedName $p.PublishedName }
        'Install' { New-WdtInstallPlan -Context $Context -Path $p.Path -Install:$p.Install }
        'Restore' { New-WdtRestorePlan -Context $Context -BackupId $p.BackupId -Folder $p.Folder -Install:$p.Install }
    }
}

# Runs one add-driver while its files are locked and still match the preview.
function Invoke-LockedInstall($Context, $Item) {
    $streams = Lock-Package $Item.Command[1]
    try {
        if ((Get-WdtPackageFingerprint -InfPath $Item.Command[1]) -ne $Item.Fingerprint) { throw 'The driver files changed after the preview.' }
        Invoke-WdtTool -Name pnputil -Arguments $Item.Command -AllowChange -Runner $Context.Runner
    } finally {
        foreach ($stream in $streams) { $stream.Dispose() }
    }
}

function Invoke-WdtPlan {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Context,
        [Parameter(Mandatory = $true)]$Plan,
        [Parameter(Mandatory = $true)][string]$PlanId,
        [string[]]$Acknowledge = @(),
        [scriptblock]$OnProgress,
        [scriptblock]$CancelRequested
    )
    $gate = Assert-WdtElevated -Operation $Plan.Type.ToLowerInvariant() -Elevated $Context.Elevated
    if (-not $gate.Success) { return $gate }
    if ($PlanId -ne $Plan.Id) { return New-WdtResult -Code 6 -Message 'The plan ID does not match. Preview the plan again.' }
    $missing = @($Plan.Items | Where-Object { $_.Risk -ne 'SAFE' -and $Acknowledge -notcontains $_.Target })
    if ($missing.Count) { return New-WdtResult -Code 6 -Message "Confirmation is needed for: $(($missing | ForEach-Object Target) -join ', ')" }

    Invoke-WdtLocked {
        $fresh = Get-FreshPlan $Context $Plan
        if (-not $fresh.Success) { return $fresh }
        if ($fresh.Data[0].Id -ne $Plan.Id) { return New-WdtResult -Code 9 -Message 'The system or the files changed after the preview. Build the plan again.' }

        # Run what was just read from the system, not the objects the caller handed in.
        $Plan = $fresh.Data[0]
        $unconfirmed = @($Plan.Items | Where-Object { $_.Risk -ne 'SAFE' -and $Acknowledge -notcontains $_.Target })
        if ($unconfirmed.Count) { return New-WdtResult -Code 6 -Message "Confirmation is needed for: $(($unconfirmed | ForEach-Object Target) -join ', ')" }

        $operation = [guid]::NewGuid().ToString('N')
        $targets = ($Plan.Items | ForEach-Object Target) -join ','
        Write-WdtOperation $Context $operation $Plan.Type 'Start' $targets

        $recovery = $null
        if ($Plan.Type -eq 'Cleanup') {
            $backup = New-WdtBackup -Context $Context -PublishedName ($Plan.Items | ForEach-Object Target)
            if (-not $backup.Success) {
                Write-WdtOperation $Context $operation $Plan.Type 'End' '' 'Failed'
                return New-WdtResult -Code 8 -Message "Nothing was removed. The recovery export failed: $($backup.Message)" -LogId $operation
            }
            $recovery = $backup.Data[0].Path
        }

        $results = @()
        $reboot = $false; $failed = $false; $cancelled = $false
        $index = 0
        foreach ($item in $Plan.Items) {
            $index++
            $record = [pscustomobject]@{ Target = $item.Target; Command = 'pnputil ' + ($item.Command -join ' '); Outcome = 'Skipped'; ExitCode = $null; Recovery = $recovery }
            $results += $record
            if ($failed -or $cancelled) { continue }
            if ($index -gt 1 -and $CancelRequested -and (& $CancelRequested)) { $cancelled = $true; continue }
            if ($OnProgress) { & $OnProgress $index $Plan.Items.Count $item.Target }
            try {
                if ($item.Command[0] -eq '/add-driver') { $run = Invoke-LockedInstall $Context $item }
                else { $run = Invoke-WdtTool -Name pnputil -Arguments $item.Command -AllowChange -Runner $Context.Runner }
                $record.ExitCode = $run.ExitCode
                if ($run.ExitCode -eq 3010 -or $run.ExitCode -eq 1641) { $reboot = $true; $record.Outcome = 'Done (restart required)' }
                elseif ($run.ExitCode -eq 0) { $record.Outcome = 'Done' }
                elseif ($run.ExitCode -eq 259 -and $item.Command[0] -eq '/add-driver') { $record.Outcome = 'Already present' }
                else { $record.Outcome = 'Failed'; $failed = $true }
            } catch {
                $record.Outcome = 'Failed'; $failed = $true
            }
        }

        $done = @($results | Where-Object { $_.Outcome -notin 'Failed', 'Skipped' }).Count
        $code = 0; $outcome = 'Success'; $message = "$done of $($Plan.Items.Count) completed."
        if ($failed) { $code = if ($done) { 7 } else { 1 }; $outcome = 'Failed'; $message = "Stopped after a failure. $message" }
        elseif ($cancelled) { $code = 6; $outcome = 'Cancelled'; $message = "Cancelled between packages. $message" }
        elseif ($reboot) { $code = 3010; $message = "$message Restart Windows to finish." }
        if ($recovery) { $message = "$message Recovery backup: $recovery" }
        Write-WdtOperation $Context $operation $Plan.Type 'End' '' $outcome
        New-WdtResult -Code $code -Message $message -Data $results -LogId $operation
    }
}
