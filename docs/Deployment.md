# Deployment

**Status: package and install scripts implemented; installation into Program Files has not been tried elevated.**

## Build

```powershell
.\build\New-Package.ps1
```

Writes `dist\WinDriverToolkit-<version>.zip` and `.sha256`: `wdt.ps1`, `Setup.cmd`, `Start.cmd`, `README.md`, `src/`, `config/`, `install/`, and two user documents (`docs/CLI_Reference.md`, `docs/Driver_Management.md`).

Tests: `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Invoke-Tests.ps1` (Pester 5.5 or later).

## Requirements on the target

Windows 11, Windows PowerShell 5.1. No Pester or other modules at run time.

## Install

Unzip, then double-click `Setup.cmd` (runs `install\Setup.ps1`, which asks for administrator rights), or run `.\install\Install.ps1` from an elevated PowerShell (default `%ProgramFiles%\WinDriverToolkit`, `-Destination`, `-NoShortcut`). It refuses a non-empty folder that is not an earlier installation, and as administrator any folder that is not directly under Program Files (exit 5). An upgrade copies over the old files.

## Uninstall

`.\install\Uninstall.ps1` in the installed folder removes only the files listed in `install-manifest.json` and the shortcut. Backups, logs and settings are kept.

## Execution policy

The toolkit does not change machine policy. The shortcut starts with `-ExecutionPolicy Bypass` for that process only, which organisational policy can override. The scripts are not signed; no certificate exists.

## Release checklist

All tests pass; the manual checks in Testing.md; documents match behaviour.
