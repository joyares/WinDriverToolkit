Set-StrictMode -Version 2.0
Import-Module (Join-Path $PSScriptRoot '..\Core\Result.psm1')
Import-Module (Join-Path $PSScriptRoot '..\Core\Security.psm1')
Import-Module (Join-Path $PSScriptRoot '..\Core\History.psm1')
Import-Module (Join-Path $PSScriptRoot '..\Providers\Tool.psm1')
Import-Module (Join-Path $PSScriptRoot '..\Inventory\Inventory.psm1')
Import-Module (Join-Path $PSScriptRoot '..\Install\Inf.psm1')
Import-Module (Join-Path $PSScriptRoot 'Manifest.psm1')

$script:IdPattern = '^\d{8}-\d{6}-[0-9a-f]{4}$'

function Get-WdtFileHashText {
    param([string]$Path)
    (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function New-ManifestEntry {
    param([string]$Root, [IO.DirectoryInfo]$Folder, $Package)
    $files = @(Get-ChildItem -LiteralPath $Folder.FullName -Recurse -File | ForEach-Object {
            [ordered]@{ path = $_.FullName.Substring($Root.Length + 1); sha256 = Get-WdtFileHashText $_.FullName; length = $_.Length }
        })
    $inf = @(Get-ChildItem -LiteralPath $Folder.FullName -Filter '*.inf' -File)
    if (-not $inf.Count) { throw "No INF was exported into $($Folder.Name)." }
    $info = Get-WdtInfInfo -Path $inf[0].FullName
    $entry = [ordered]@{
        folder = $Folder.Name; publishedName = $null; originalName = $inf[0].Name; provider = $info.Provider
        className = $info.ClassName; version = [string]$info.Version; hardwareIds = $info.HardwareIds
        signature = $info.Signature; files = $files
    }
    if ($Package) {
        $entry.publishedName = $Package.PublishedName; $entry.originalName = $Package.OriginalName
        $entry.provider = $Package.Provider; $entry.className = $Package.ClassName; $entry.version = [string]$Package.Version
    }
    $entry
}

function New-WdtBackup {
    <# Exports third-party packages. The manifest is written last: no manifest means incomplete. #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Context,
        [string[]]$PublishedName,
        [switch]$All,
        $Snapshot,
        [scriptblock]$OnProgress,
        [scriptblock]$CancelRequested
    )
    if (-not $Snapshot) { $Snapshot = Get-WdtInventory -Context $Context }
    $targets = @()
    if ($All) { $targets = @($Snapshot.Packages) }
    else {
        foreach ($name in $PublishedName) {
            $package = @($Snapshot.Packages | Where-Object { $_.PublishedName -eq $name })
            if (-not $package.Count) { return New-WdtResult -Code 4 -Message "Package '$name' was not found." }
            $targets += $package[0]
        }
    }
    if (-not $targets.Count) { return New-WdtResult -Code 2 -Message 'No packages were selected.' }

    Invoke-WdtLocked {
        Initialize-WdtDataFolder -Path $Context.BackupRoot -Elevated $Context.Elevated
        $needed = 100MB
        if ($All) { $needed = 1GB }
        $root = [IO.Path]::GetPathRoot($Context.BackupRoot)
        if ($root -match '^[A-Za-z]:' -and (New-Object IO.DriveInfo $root).AvailableFreeSpace -lt $needed) {
            return New-WdtResult -Code 10 -Message "Not enough free space on $root for the backup."
        }
        $id = '{0}-{1}' -f (Get-Date -Format 'yyyyMMdd-HHmmss'), ([guid]::NewGuid().ToString('N').Substring(0, 4))
        $path = Join-Path $Context.BackupRoot $id
        [void][IO.Directory]::CreateDirectory($path)
        $operation = [guid]::NewGuid().ToString('N')
        Write-WdtOperation $Context $operation 'Backup' 'Start' (($targets | ForEach-Object PublishedName) -join ',')
        try {
            $entries = @()
            if ($All -and $Context.Elevated) {
                $run = Invoke-WdtTool -Name dism -Arguments '/online', '/export-driver', "/destination:$path" -AllowChange -Runner $Context.Runner
                if ($run.ExitCode -ne 0 -and $run.ExitCode -ne 3010) { throw "DISM export failed with exit code $($run.ExitCode)." }
                foreach ($folder in (Get-ChildItem -LiteralPath $path -Directory)) {
                    $inf = @(Get-ChildItem -LiteralPath $folder.FullName -Filter '*.inf' -File)
                    $match = @($targets | Where-Object { $inf.Count -and $_.OriginalName -eq $inf[0].Name })
                    $package = $null
                    if ($match.Count -eq 1) { $package = $match[0] }
                    $entries += New-ManifestEntry $path $folder $package
                }
            } else {
                $index = 0
                foreach ($package in $targets) {
                    if ($CancelRequested -and (& $CancelRequested)) { throw 'Cancelled.' }
                    $index++
                    if ($OnProgress) { & $OnProgress $index $targets.Count $package.PublishedName }
                    $folderName = '{0}_{1}' -f ($package.PublishedName -replace '\.inf$', ''), ($package.OriginalName -replace '\.inf$', '' -replace '[^\w.-]', '_')
                    $folder = [IO.Directory]::CreateDirectory((Join-Path $path $folderName))
                    $run = Invoke-WdtTool -Name pnputil -Arguments '/export-driver', $package.PublishedName, $folder.FullName -AllowChange -Runner $Context.Runner
                    if ($run.ExitCode -ne 0) { throw "Export of $($package.PublishedName) failed with exit code $($run.ExitCode)." }
                    $entries += New-ManifestEntry $path $folder $package
                }
            }
            if (-not $entries.Count) { throw 'Nothing was exported.' }
            $manifest = [ordered]@{
                schemaVersion = 1; toolVersion = '1.0.0'; createdUtc = [DateTime]::UtcNow.ToString('o')
                osBuild = [string][Environment]::OSVersion.Version; architecture = $env:PROCESSOR_ARCHITECTURE; packages = @($entries)
            }
            ConvertTo-Json -InputObject $manifest -Depth 8 | Set-Content -LiteralPath (Join-Path $path 'manifest.json') -Encoding UTF8
            $check = Test-WdtBackup -Path $path
            if (-not $check.Success) { throw 'The backup did not pass verification.' }
            Write-WdtOperation $Context $operation 'Backup' 'End' '' 'Success'
            New-WdtResult -Message "Backed up $($entries.Count) package(s) to $path." -LogId $operation -Data ([pscustomobject]@{ Id = $id; Path = $path; PackageCount = $entries.Count })
        } catch {
            Write-WdtOperation $Context $operation 'Backup' 'End' '' 'Failed'
            New-WdtResult -Code 1 -Message "Backup failed: $($_.Exception.Message) The folder $path is incomplete." -LogId $operation
        }
    }
}

function Test-WdtBackup {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Path)
    $manifest = Read-WdtManifest $Path
    if (-not $manifest) {
        return New-WdtResult -Code 8 -Message 'The backup is incomplete: no readable manifest.' -Data ([pscustomobject]@{ Status = 'Incomplete'; Problems = @('manifest.json is missing') })
    }
    $root = (Resolve-Path -LiteralPath $Path).ProviderPath.TrimEnd('\')
    $problems = @()
    $listed = @{}
    foreach ($package in $manifest.packages) {
        if ([string]$package.folder -notmatch '^[\w.-]+$' -or $package.folder -in '.', '..') { $problems += "Invalid package folder: $($package.folder)"; continue }
        foreach ($file in $package.files) {
            $full = [IO.Path]::GetFullPath((Join-Path $root $file.path))
            if (-not $full.StartsWith("$root\", [StringComparison]::OrdinalIgnoreCase)) { $problems += "Path leaves the backup: $($file.path)"; continue }
            $listed[$full.ToLowerInvariant()] = $true
            if (-not (Test-Path -LiteralPath $full -PathType Leaf)) { $problems += "Missing: $($file.path)" }
            elseif ((Get-WdtFileHashText $full) -ne $file.sha256) { $problems += "Changed: $($file.path)" }
        }
    }
    foreach ($item in (Get-ChildItem -LiteralPath $root -Recurse -File)) {
        if ($item.Name -ne 'manifest.json' -and -not $listed.ContainsKey($item.FullName.ToLowerInvariant())) { $problems += "Not in the manifest: $($item.Name)" }
    }
    if ($problems.Count) {
        return New-WdtResult -Code 8 -Message "The backup failed verification ($($problems.Count) problem(s))." -Data ([pscustomobject]@{ Status = 'Tampered'; Problems = $problems })
    }
    New-WdtResult -Message 'Backup verified.' -Data ([pscustomobject]@{ Status = 'Verified'; Problems = @() })
}

function Get-WdtBackup {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Context, [string]$Id)
    if (-not (Test-Path -LiteralPath $Context.BackupRoot)) { return }
    foreach ($folder in (Get-ChildItem -LiteralPath $Context.BackupRoot -Directory | Sort-Object Name -Descending)) {
        if ($folder.Name -notmatch $script:IdPattern -or ($Id -and $folder.Name -ne $Id)) { continue }
        $manifest = Read-WdtManifest $folder.FullName
        $size = (Get-ChildItem -LiteralPath $folder.FullName -Recurse -File | Measure-Object Length -Sum)
        [pscustomobject]@{
            Id           = $folder.Name
            Path         = $folder.FullName
            Status       = (Test-WdtBackup -Path $folder.FullName).Data[0].Status
            OsBuild      = if ($manifest) { $manifest.osBuild } else { $null }
            PackageCount = if ($manifest) { @($manifest.packages).Count } else { 0 }
            SizeBytes    = if ($size) { [long]$size.Sum } else { 0 }
            Packages     = if ($manifest) { @($manifest.packages) } else { @() }
        }
    }
}
