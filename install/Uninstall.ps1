# Removes the files the installer copied. Backups, logs and settings are kept.
# Exit codes: 0 removed, 3 administrator needed, 4 no installation found.
param([string]$Destination = (Split-Path -Parent $PSScriptRoot))
$ErrorActionPreference = 'Stop'
$Destination = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Destination).TrimEnd('\')
$manifest = Join-Path $Destination 'install-manifest.json'
if (-not (Test-Path -LiteralPath $manifest)) {
    [Console]::Error.WriteLine("No installation was found in $Destination.")
    exit 4
}
$installed = Get-Content -LiteralPath $manifest -Raw -Encoding UTF8 | ConvertFrom-Json
try {
    $folders = @{}
    foreach ($relative in $installed.files) {
        $path = [IO.Path]::GetFullPath((Join-Path $Destination $relative))
        # A tampered manifest must not reach outside the installation.
        if (-not $path.StartsWith("$Destination\", [StringComparison]::OrdinalIgnoreCase)) { continue }
        if (Test-Path -LiteralPath $path -PathType Leaf) { Remove-Item -LiteralPath $path -Force }
        $parent = Split-Path -Parent $path
        while ($parent.Length -gt $Destination.Length) { $folders[$parent] = $true; $parent = Split-Path -Parent $parent }
    }
    foreach ($folder in ($folders.Keys | Sort-Object Length -Descending)) {
        if ((Test-Path -LiteralPath $folder) -and -not @(Get-ChildItem -LiteralPath $folder -Force).Count) { Remove-Item -LiteralPath $folder }
    }
    if ($installed.shortcut -and $installed.shortcut -like '*\WinDriver Toolkit.lnk' -and (Test-Path -LiteralPath $installed.shortcut)) { Remove-Item -LiteralPath $installed.shortcut -Force }
    Remove-Item -LiteralPath $manifest -Force
    if (-not @(Get-ChildItem -LiteralPath $Destination -Force).Count) { Remove-Item -LiteralPath $Destination }
} catch [UnauthorizedAccessException] {
    [Console]::Error.WriteLine('Administrator rights are needed to uninstall.')
    exit 3
}
"Removed WinDriver Toolkit from $Destination. Backups, logs and settings were kept."
exit 0
