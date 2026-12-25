# Runs Install.ps1 for Setup.cmd: asks for administrator rights and keeps the result on screen.
# Exit codes: those of Install.ps1, or 6 when the administrator request is declined.
param([string]$Destination, [switch]$NoShortcut, [switch]$NoElevate, [switch]$NoPause)
$ErrorActionPreference = 'Stop'

function Wait-Reader { if (-not $NoPause) { [void](Read-Host 'Press Enter to close') } }

$principal = New-Object Security.Principal.WindowsPrincipal ([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $NoElevate -and -not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    $arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    if ($Destination) { $arguments += " -Destination `"$($Destination.TrimEnd('\'))`"" }
    if ($NoShortcut) { $arguments += ' -NoShortcut' }
    try {
        Start-Process powershell.exe -ArgumentList $arguments -Verb RunAs
        exit 0
    } catch {
        Write-Host 'Nothing was installed: administrator approval was not given.'
        Wait-Reader
        exit 6
    }
}

$install = @{ NoShortcut = $NoShortcut }
if ($Destination) { $install.Destination = $Destination }
try {
    & (Join-Path $PSScriptRoot 'Install.ps1') @install
    $code = $LASTEXITCODE
} catch {
    Write-Host "Installation failed: $($_.Exception.Message)"
    $code = 1
}
if ($code -eq 0) { Write-Host 'Done. Open "WinDriver Toolkit" from the Start menu.' }
Wait-Reader
exit $code
