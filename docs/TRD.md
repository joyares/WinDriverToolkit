# Technical Requirements

**Status: implemented in 1.0.0.**

## Platform

Windows 11 x64, Windows PowerShell 5.1, WPF/XAML, .NET Framework 4.8+. ARM64 is untested and unsupported until tested. All scripts use `Set-StrictMode -Version 2.0`; source files are ASCII, or UTF-8 with BOM if they need other characters (5.1 reads BOM-less files as ANSI).

## External tools

Called by full path under `%SystemRoot%\System32`, with arguments passed as an array. Paths to these tools are not configurable.

| Need | Primary | Fallback |
|---|---|---|
| Packages | `pnputil /enum-drivers /devices /format xml` | CIM (`Win32_PnPSignedDriver`); cleanup is then disabled |
| Devices | `pnputil /enum-devices /deviceids /drivers /format xml` | `Win32_PnPEntity` + `Win32_PnPSignedDriver` |
| Export one | `pnputil /export-driver` | none |
| Export all | `dism /online /export-driver` (elevated) | `pnputil /export-driver` per package |
| Install | `pnputil /add-driver <inf> [/install]` | none |
| Remove | `pnputil /delete-driver <oem#.inf>` | none |

Capability detection runs each query switch once and records what works.

## Exit codes from tools

Expected Win32 values: 0 success, 3010 reboot required, 1641 reboot started, 740 elevation required, 259 nothing to do. Microsoft's pages did not document PnPUtil's codes; confirm each in a VM before Phase 6 ends. Any unknown code is a failure.

## Data model

`Device`: InstanceId, Name, Manufacturer, ClassName, ClassGuid, Status, Present, ProblemCode, HardwareIds, CompatibleIds, PublishedInf, ExtensionInfs.

`DriverPackage`: PublishedName, OriginalName, Provider, ClassName, ClassGuid, Version, Date, Signer, Attributes, DeviceIds.

Version strings are `MM/dd/yyyy a.b.c.d`; parse with the invariant culture into `Date` and `[version]`. Unavailable values are `$null`.

## Configuration

Order: shipped `config/defaults.json`, then `%ProgramData%\WinDriverToolkit\settings.json`, then `%LOCALAPPDATA%\WinDriverToolkit\settings.json`. When elevated, the user `backupRoot` is ignored, and the machine file is read only if it and its folder are owned by Windows or an administrator and ordinary users cannot write there. Protection rules (`config/protection.rules.json`) and the source catalog are read only from the program folder. Invalid JSON stops the command.

```json
{ "schemaVersion": 1, "backupRoot": "%ProgramData%\\WinDriverToolkit\\Backups",
  "logRetentionDays": 90, "theme": "System", "density": "Comfortable",
  "sidebar": "Expanded", "redactSerials": false }
```

## Logging

JSON Lines, one event per line: `time` (UTC ISO 8601), `level`, `operationId`, `module`, `event`, `target`, `command`, `exitCode`, `durationMs`, `message`. A change is logged before it starts and after it ends, so an interrupted run is visible. If the audit log cannot be written, system changes do not start. Daily logs older than `logRetentionDays` are deleted when the window or CLI starts.

## Performance

The window keeps one snapshot, refreshed on demand and after a change; every plan reads fresh data. A full snapshot of 390 devices and 170 packages took about 6 to 8 s on the development PC. Never call `Get-PnpDeviceProperty` in a per-device loop.
