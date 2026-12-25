# Builds the release zip and its SHA-256 file.
param([string]$OutDirectory = (Join-Path $PSScriptRoot '..\dist'))
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$version = (Import-PowerShellDataFile (Join-Path $root 'src\WDT\WDT.psd1')).ModuleVersion
$stage = Join-Path ([IO.Path]::GetTempPath()) ('wdt-package-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force $stage, $OutDirectory | Out-Null
try {
    foreach ($item in 'wdt.ps1', 'Setup.cmd', 'Start.cmd', 'README.md', 'LICENSE', 'src', 'config', 'install') { Copy-Item (Join-Path $root $item) $stage -Recurse }
    New-Item -ItemType Directory (Join-Path $stage 'docs') | Out-Null
    # Only the documents written for users; the rest describe development.
    foreach ($doc in 'CLI_Reference.md', 'Driver_Management.md') { Copy-Item (Join-Path $root "docs\$doc") (Join-Path $stage 'docs') }
    Get-ChildItem $stage -Recurse -Filter .gitkeep -Force | Remove-Item -Force
    $zip = Join-Path $OutDirectory "WinDriverToolkit-$version.zip"
    Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $zip -Force
    $hash = (Get-FileHash $zip -Algorithm SHA256).Hash
    Set-Content -LiteralPath "$zip.sha256" -Value "$hash  $(Split-Path -Leaf $zip)" -Encoding ASCII
    "Created $zip"
    "SHA-256 $hash"
} finally {
    Remove-Item -LiteralPath $stage -Recurse -Force
}
