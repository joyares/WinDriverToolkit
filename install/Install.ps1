# Copies WinDriver Toolkit into a folder (default: Program Files) and adds a Start menu shortcut.
# Exit codes: 0 installed, 3 administrator needed, 5 destination holds other files.
param(
    [string]$Destination = (Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'WinDriverToolkit'),
    [switch]$NoShortcut,
    # Applies the administrator checks without elevation; for tests.
    [switch]$AssumeElevated
)
$ErrorActionPreference = 'Stop'
$source = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$Destination = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Destination)
$manifest = Join-Path $Destination 'install-manifest.json'

if ((Test-Path -LiteralPath $Destination) -and -not (Test-Path -LiteralPath $manifest) -and @(Get-ChildItem -LiteralPath $Destination -Force).Count) {
    [Console]::Error.WriteLine("$Destination is not empty and is not an earlier installation. Choose another folder.")
    exit 5
}
Import-Module (Join-Path $source 'src\WDT\Core\Security.psm1')
$elevated = $AssumeElevated -or ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
# What runs as administrator must not sit where others can swap it. Under Program Files only
# administrators can create, rename or replace the folder or anything above it.
$programFiles = [Environment]::GetFolderPath('ProgramFiles').TrimEnd('\')
# A direct child only: a folder further down could have a parent that others may rename or replace.
if ($elevated -and (Split-Path -Parent ([IO.Path]::GetFullPath($Destination).TrimEnd('\'))) -ne $programFiles) {
    [Console]::Error.WriteLine("As administrator, install into a folder directly under $programFiles (the default). For another folder, run without administrator rights.")
    exit 5
}
if ($elevated -and (Test-Path -LiteralPath $Destination)) {
    $existing = @($Destination) + @(Get-ChildItem -LiteralPath $Destination -Recurse -Force | ForEach-Object FullName)
    if (@($existing | Where-Object { -not (Test-WdtTrustedPath -Path $_) }).Count) {
        [Console]::Error.WriteLine("Others can change $Destination. Delete it or choose another folder.")
        exit 5
    }
}
try { New-Item -ItemType Directory -Force $Destination | Out-Null }
catch [UnauthorizedAccessException] {
    [Console]::Error.WriteLine("Administrator rights are needed to install into $Destination.")
    exit 3
}
if ($elevated -and -not (Test-WdtTrustedPath -Path $Destination)) {
    [Console]::Error.WriteLine("Others can change $Destination. Nothing was copied.")
    exit 5
}

$files = @()
foreach ($item in 'wdt.ps1', 'README.md', 'LICENSE', 'src', 'config', 'docs', 'install') {
    $path = Join-Path $source $item
    if (-not (Test-Path -LiteralPath $path)) { continue }
    $found = if (Test-Path -LiteralPath $path -PathType Container) { Get-ChildItem -LiteralPath $path -Recurse -File } else { Get-Item -LiteralPath $path }
    foreach ($file in $found) {
        $relative = $file.FullName.Substring($source.Length).TrimStart('\')
        $to = Join-Path $Destination $relative
        New-Item -ItemType Directory -Force (Split-Path -Parent $to) | Out-Null
        Copy-Item -LiteralPath $file.FullName -Destination $to -Force
        $files += $relative
    }
}

$shortcut = $null
if (-not $NoShortcut) {
    $programs = [Environment]::GetFolderPath('CommonPrograms')
    if (-not $Destination.StartsWith([Environment]::GetFolderPath('ProgramFiles'), [StringComparison]::OrdinalIgnoreCase)) { $programs = [Environment]::GetFolderPath('Programs') }
    $shortcut = Join-Path $programs 'WinDriver Toolkit.lnk'
    $link = (New-Object -ComObject WScript.Shell).CreateShortcut($shortcut)
    $link.TargetPath = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $link.Arguments = "-NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$(Join-Path $Destination 'src\Gui\App.ps1')`""
    $link.WorkingDirectory = $Destination
    $link.Save()
}
ConvertTo-Json -InputObject ([ordered]@{ files = $files; shortcut = $shortcut }) | Set-Content -LiteralPath $manifest -Encoding UTF8
"Installed $($files.Count) files into $Destination"
exit 0
