#requires -Version 5.1
# WinDriver Toolkit command line. Presentation only: driver logic lives in src\WDT.
# Arguments are read from $args so that usage errors get exit code 2 and valid JSON.
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

$commands = [ordered]@{
    inventory = @{ Summary = 'List devices (or -Packages)'; Actions = @(); Switches = @('Problem', 'Disconnected', 'Packages'); Values = @('Category') }
    usb       = @{ Summary = 'List USB and Android devices'; Actions = @(); Switches = @(); Values = @('Vendor', 'Mode') }
    other     = @{ Summary = 'List other hardware by category'; Actions = @(); Switches = @(); Values = @('Category') }
    backup    = @{ Summary = 'Back up driver packages'; Actions = @('create', 'list', 'verify'); Switches = @('All'); Values = @('Package', 'Id') }
    restore   = @{ Summary = 'Restore drivers from a backup'; Actions = @(); Switches = @('Install', 'DryRun', 'Yes'); Values = @('Id', 'Package', 'PlanId', 'Acknowledge') }
    install   = @{ Summary = 'Install INF driver packages'; Actions = @(); Switches = @('Recurse', 'Install', 'DryRun', 'Yes'); Values = @('Path', 'PlanId', 'Acknowledge') }
    cleanup   = @{ Summary = 'List or remove unused driver packages'; Actions = @(); Switches = @('DryRun', 'Execute', 'Yes'); Values = @('Package', 'PlanId', 'Acknowledge') }
    health    = @{ Summary = 'Check driver health'; Actions = @(); Switches = @(); Values = @() }
    report    = @{ Summary = 'Export reports'; Actions = @(); Switches = @('Redact'); Values = @('Type', 'Format', 'OutPath') }
}

function Get-Usage([string]$Command) {
    if ($Command) {
        $entry = $commands[$Command]
        $parts = @()
        if ($entry.Actions.Count) { $parts += "[$($entry.Actions -join '|')]" }
        $parts += @($entry.Values | ForEach-Object { "[-$_ <value>]" })
        $parts += @($entry.Switches | ForEach-Object { "[-$_]" })
        return "Usage: wdt.ps1 $Command $($parts -join ' ') [-Json] [-Help]`n$($entry.Summary)."
    }
    $lines = @('Usage: wdt.ps1 <command> [action] [options] [-Json] [-Help]', '', 'Commands:')
    foreach ($name in $commands.Keys) { $lines += '  {0,-10} {1}' -f $name, $commands[$name].Summary }
    $lines += @('', 'install, restore and cleanup only preview unless -PlanId (from a preview) or -Yes (safe items only) is given.')
    $lines -join "`n"
}

function Read-CommandLine([object[]]$Raw) {
    $line = @{ Command = ''; Action = ''; Options = @{}; Json = $false; Help = $false; Error = '' }
    $tokens = @(foreach ($a in $Raw) { if ($a -is [array]) { $a -join ',' } else { [string]$a } })
    $line.Json = $tokens -contains '-Json'
    $words = @()
    for ($i = 0; $i -lt $tokens.Count; $i++) {
        $token = $tokens[$i]
        if ($token -eq '-Json') { continue }
        if ($token -eq '-Help') { $line.Help = $true; continue }
        if (-not $token.StartsWith('-')) {
            if (-not $line.Command) {
                $line.Command = $token.ToLowerInvariant()
                if ($line.Command -eq 'help') { $line.Command = ''; $line.Help = $true }
                elseif (-not $commands.Contains($line.Command)) { $line.Error = "Unknown command: $token."; break }
            } elseif (-not $line.Action -and $commands[$line.Command].Actions -contains $token) { $line.Action = $token.ToLowerInvariant() }
            else { $line.Error = "Unknown argument: $token."; break }
            continue
        }
        $name = $token.Substring(1)
        if ($line.Command -and $commands[$line.Command].Switches -contains $name) { $line.Options[$name] = $true }
        elseif ($line.Command -and $commands[$line.Command].Values -contains $name) {
            if ($i + 1 -ge $tokens.Count -or $tokens[$i + 1].StartsWith('-')) { $line.Error = "$token needs a value."; break }
            $line.Options[$name] = $tokens[++$i]
        } else { $line.Error = "Unknown option: $token."; break }
    }
    $line
}

function Get-List($Options, [string]$Name) {
    if ($Options[$Name]) { @($Options[$Name] -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ }) } else { @() }
}

function ConvertTo-Plain($Record) {
    $copy = [ordered]@{}
    foreach ($p in $Record.PSObject.Properties) {
        $value = $p.Value
        if ($value -is [version]) { $value = [string]$value }
        elseif ($value -is [datetime]) { $value = $value.ToString('yyyy-MM-dd') }
        $copy[$p.Name] = $value
    }
    [pscustomobject]$copy
}

function Invoke-Change($Context, $Built, $Options) {
    # Preview unless the caller proves they saw the plan (-PlanId) or every item is safe (-Yes).
    if (-not $Built.Success) { return $Built }
    $plan = $Built.Data[0]
    $planId = $Options['PlanId']
    if (-not $planId -and $Options['Yes'] -and -not @($plan.Items | Where-Object Risk -ne 'SAFE').Count) { $planId = $plan.Id }
    if ($Options['DryRun'] -or -not $planId) {
        $lines = @("Preview only. Plan ID: $($plan.Id)") + @($plan.Items | ForEach-Object { "  [$($_.Risk)] pnputil $($_.Command -join ' ')  ($($_.Reason))" }) + @($plan.Warnings | ForEach-Object { "Warning: $_" })
        return New-WdtResult -Message ($lines -join "`n") -Data ([pscustomobject]@{ id = $plan.Id; type = $plan.Type; items = $plan.Items; warnings = $plan.Warnings })
    }
    Invoke-WdtPlan -Context $Context -Plan $plan -PlanId $planId -Acknowledge (Get-List $Options 'Acknowledge')
}

function Invoke-WdtCommandLine($Line) {
    $o = $Line.Options
    $usage = { param($text) New-WdtResult -Code 2 -Message "$text Run wdt.ps1 $($Line.Command) -Help." }
    switch ($Line.Command) {
        'backup' {
            if (-not $Line.Action) { return & $usage 'An action is required: create, list or verify.' }
            if ($Line.Action -eq 'create' -and -not ($o['All'] -or $o['Package'])) { return & $usage 'Use -All or -Package.' }
            if ($Line.Action -eq 'verify' -and -not $o['Id']) { return & $usage '-Id is required.' }
        }
        'restore' { if (-not $o['Id']) { return & $usage '-Id is required.' } }
        'install' { if (-not $o['Path']) { return & $usage '-Path is required.' } }
        'cleanup' { if ($o['Execute'] -and -not $o['Package']) { return & $usage '-Package is required.' } }
        'report' {
            if (@('Inventory', 'Problems', 'Backups', 'Installs', 'Cleanup', 'Health') -notcontains $o['Type']) { return & $usage '-Type must be Inventory, Problems, Backups, Installs, Cleanup or Health.' }
            if ($o['Format'] -and @('Csv', 'Json', 'Txt') -notcontains $o['Format']) { return & $usage '-Format must be Csv, Json or Txt.' }
        }
    }

    $context = New-WdtContext
    Remove-WdtOldLog -Directory $context.LogDirectory -RetentionDays $context.Config.logRetentionDays
    switch ($Line.Command) {
        'inventory' {
            $s = Get-WdtInventory -Context $context
            $records = if ($o['Packages']) { $s.Packages } else { $s.Devices }
            if ($o['Category']) { $records = $records | Where-Object Category -eq $o['Category'] }
            if ($o['Problem']) { $records = $records | Where-Object ProblemCode }
            if ($o['Disconnected']) { $records = $records | Where-Object Present -eq $false }
            $columns = if ($o['Packages']) { 'PublishedName', 'OriginalName', 'Provider', 'ClassName', 'Version', 'Risk' } else { 'Name', 'Category', 'Status', 'PublishedInf', 'Version', 'Risk' }
            return Format-Records $records $columns $Line.Json
        }
        'usb' {
            $records = (Get-WdtInventory -Context $context).Devices | Where-Object { $_.Usb } | ForEach-Object {
                [pscustomobject]@{ Name = $_.Name; Vendor = $_.Usb.Vendor; Mode = $_.Usb.Mode; Confidence = $_.Usb.Confidence; VidPid = $_.Usb.VidPid; Present = $_.Present; PublishedInf = $_.PublishedInf; InstanceId = $_.InstanceId }
            }
            if ($o['Vendor']) { $records = $records | Where-Object Vendor -like "*$($o['Vendor'])*" }
            if ($o['Mode']) { $records = $records | Where-Object Mode -eq $o['Mode'] }
            return Format-Records $records @('Name', 'Vendor', 'Mode', 'Confidence', 'VidPid', 'Present', 'PublishedInf') $Line.Json
        }
        'other' {
            $records = (Get-WdtInventory -Context $context).Devices | Where-Object { -not ($_.Usb -and $_.Usb.IsAndroid) }
            if ($o['Category']) { $records = $records | Where-Object Category -eq $o['Category'] }
            return Format-Records $records @('Name', 'Category', 'Provider', 'PublishedInf', 'Version', 'Status') $Line.Json
        }
        'health' { return Format-Records (Get-WdtHealth -Snapshot (Get-WdtInventory -Context $context)) @('Severity', 'Type', 'Name', 'ProblemCode', 'PublishedInf') $Line.Json }
        'backup' {
            if ($Line.Action -eq 'list') { return Format-Records (Get-WdtBackup -Context $context) @('Id', 'Status', 'PackageCount', 'SizeBytes', 'Path') $Line.Json }
            if ($Line.Action -eq 'verify') {
                $found = @(Get-WdtBackup -Context $context -Id $o['Id'])
                if (-not $found.Count) { return New-WdtResult -Code 4 -Message "Backup '$($o['Id'])' was not found." }
                return Test-WdtBackup -Path $found[0].Path
            }
            if ($o['All']) { return New-WdtBackup -Context $context -All }
            return New-WdtBackup -Context $context -PublishedName (Get-List $o 'Package')
        }
        'restore' {
            $folders = Get-List $o 'Package'
            $built = New-WdtRestorePlan -Context $context -BackupId $o['Id'] -Folder $folders -Install:([bool]$o['Install'])
            return Invoke-Change $context $built $o
        }
        'install' {
            $built = New-WdtInstallPlan -Context $context -Path $o['Path'] -Recurse:([bool]$o['Recurse']) -Install:([bool]$o['Install'])
            return Invoke-Change $context $built $o
        }
        'cleanup' {
            if (-not $o['Package']) {
                $records = (Get-WdtInventory -Context $context).Packages | Where-Object { $_.Risk -ne 'PROTECTED' -and -not @($_.DeviceIds).Count }
                return Format-Records $records @('PublishedName', 'OriginalName', 'Provider', 'ClassName', 'Version', 'Superseded', 'Risk') $Line.Json
            }
            if (-not $o['Execute']) { $o['DryRun'] = $true }
            return Invoke-Change $context (New-WdtCleanupPlan -Context $context -PublishedName (Get-List $o 'Package')) $o
        }
        'report' {
            $format = if ($o['Format']) { $o['Format'] } else { 'Csv' }
            $folder = if ($o['OutPath']) { $o['OutPath'] } else { Join-Path $context.DataRoot 'Reports' }
            $folder = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($folder)
            return Export-WdtReport -Context $context -Type $o['Type'] -Format $format -OutDirectory $folder -Redact:([bool]($o['Redact'] -or $context.Config.redactSerials))
        }
    }
}

function Format-Records($Records, [string[]]$Columns, [bool]$AsJson) {
    $records = @($Records | Where-Object { $null -ne $_ })
    if ($AsJson) { return New-WdtResult -Data @($records | ForEach-Object { ConvertTo-Plain $_ }) }
    $text = ($records | Format-Table -Property $Columns -AutoSize | Out-String -Width 220).Trim()
    New-WdtResult -Message "$text`n$($records.Count) record(s)."
}

function Write-Outcome($Result, [bool]$AsJson) {
    if ($AsJson) {
        $body = [ordered]@{
            schemaVersion  = 1
            success        = $Result.Success
            code           = $Result.Code
            message        = $Result.Message
            rebootRequired = $Result.RebootRequired
            data           = $Result.Data
        }
        [Console]::Out.WriteLine((ConvertTo-Json -InputObject $body -Depth 8))
    } elseif ($Result.Success) {
        [Console]::Out.WriteLine($Result.Message)
    } else {
        [Console]::Error.WriteLine($Result.Message)
    }
}

$json = $false
$code = 1
try {
    Import-Module (Join-Path $PSScriptRoot 'src\WDT\WDT.psd1') -Force
    $line = Read-CommandLine $args
    $json = $line.Json
    if ($line.Error) { $result = New-WdtResult -Code 2 -Message "$($line.Error) Run wdt.ps1 -Help." }
    elseif ($line.Help -or -not $line.Command) { $result = New-WdtResult -Message (Get-Usage $line.Command) }
    else { $result = Invoke-WdtCommandLine $line }
    Write-Outcome $result $json
    $code = $result.Code
} catch {
    $failure = [pscustomobject]@{ Success = $false; Code = 1; Message = "Unexpected error: $($_.Exception.Message)"; RebootRequired = $false; Data = @() }
    if ($json) { Write-Outcome $failure $true } else { [Console]::Error.WriteLine($failure.Message) }
    $code = 1
}
exit $code
