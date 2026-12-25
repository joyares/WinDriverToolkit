Set-StrictMode -Version 2.0

function Get-WdtPackageKey {
    # Published names are reused by Windows, so a package is identified by what it is.
    param([Parameter(Mandatory = $true)]$Package)
    ('{0}|{1}|{2}' -f $Package.OriginalName, $Package.Provider, $Package.Version).ToLowerInvariant()
}

function Read-WdtManifest {
    param([string]$Folder)
    $path = Join-Path $Folder 'manifest.json'
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return $null }
    try { Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json } catch { $null }
}

function Get-WdtBackedUpNames {
    param([string]$BackupRoot)
    $keys = @{}
    if ($BackupRoot -and (Test-Path -LiteralPath $BackupRoot)) {
        foreach ($folder in (Get-ChildItem -LiteralPath $BackupRoot -Directory)) {
            $manifest = Read-WdtManifest $folder.FullName
            if (-not $manifest) { continue }
            foreach ($p in $manifest.packages) { $keys[(Get-WdtPackageKey $p)] = $true }
        }
    }
    $keys
}
