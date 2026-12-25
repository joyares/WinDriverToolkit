# WinDriver Toolkit

Windows 11 Driver Management & Maintenance. Windows PowerShell 5.1, a WPF window and a command line that share one engine.

**Beta.** Looking at drivers is safe. Installing, restoring and removing have not yet been tried on a real PC by the developers: try them on a test machine first and keep a backup.

**Status: beta.** Installing, restoring and removing drivers have so far been tested only against a simulated system, not on a real one. Try them in a virtual machine first.

## Start

Unzip the whole download first. Then double-click:

- **`Setup.cmd`** installs into Program Files and adds a Start menu shortcut. Windows asks for administrator approval.
- **`Start.cmd`** runs from the unzipped folder without installing.

Windows may warn that the files came from the internet and are not signed. Continue only if you got the zip from a source you trust and its SHA-256 matches the published one. A company-managed PC may block PowerShell scripts.

Reading inventory, backing up selected packages and writing reports work as a standard user.
Installing, restoring and cleanup need an administrator.

Remove an installed copy with `install\Uninstall.ps1` in the installed folder, from an administrator PowerShell:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$env:ProgramFiles\WinDriverToolkit\install\Uninstall.ps1"
```

Backups, logs and settings are kept.

## Command line

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\wdt.ps1 -Help
```

## Safety

- Every change is previewed with the exact `pnputil` command and a plan ID before it runs.
- PROTECTED packages cannot be removed. Cleanup never uses `/force` or `/uninstall`.
- A verified recovery backup is made before cleanup. Windows offers no guaranteed rollback for driver changes.
- **SAFE means no device uses the package and a newer version of the same driver stays.** An unused driver with no newer copy is CAUTION, because hardware you plug in later may need it. Keep the backup anyway.

## More

See [docs/CLI_Reference.md](docs/CLI_Reference.md) and [docs/Driver_Management.md](docs/Driver_Management.md).

## License

MIT. See the `LICENSE` file. The software comes with no warranty: changing drivers can stop hardware or Windows from working, so keep backups.
