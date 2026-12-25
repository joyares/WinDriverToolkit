# Product Requirements — WinDriver Toolkit

**Status: implemented in 1.0.0; see Plan.md for what is verified and what is not.**

Tagline: Windows 11 Driver Management & Maintenance.

## Users and goal

A technician or power user who maintains Windows 11 PCs and uses them to service Android phones. They need to see which drivers are installed, back them up, restore or install them, remove unused ones without breaking the PC, and find problems.

## Product parts

GUI (WPF) and CLI (`wdt.ps1`), both over one PowerShell engine.

## Requirements

| ID | Module | Requirement | Acceptance check |
|---|---|---|---|
| A | Dashboard | Windows version and architecture, admin status, device count, package count, problem devices, missing drivers, recent activity, backup statistics | Values equal the engine's inventory and history for the same snapshot |
| B | USB drivers | Classify ADB/Fastboot, Google, Xiaomi/Redmi/POCO, Samsung, Qualcomm/EDL, MediaTek/Preloader, Vivo/iQOO, OPPO/Realme, OnePlus, Nothing, Motorola, other Android | Fixture devices map to the expected category and confidence |
| C | Other drivers | Network, Bluetooth, Printer/Scanner, Audio, Graphics, Chipset, Storage, Camera, HID, Display/Monitor, System/ACPI, Security, Virtual/VPN | Every device lands in one category or `Other` |
| D | Inventory | Name, manufacturer, provider, version, date, published INF, original INF, hardware IDs, instance ID, status, signature, active/disconnected, backup availability | Missing values show as unavailable, never guessed |
| E | Backup and restore | Export all or selected third-party packages, metadata, integrity check, restore, history | A tampered or truncated file fails verification |
| F | Installation | Browse INF, single and recursive, preview, result, log | Preview lists exactly what execution runs |
| G | Cleanup | Unused packages, older versions, disconnected devices, associations, dry run, confirmation, log | Protected items cannot be selected or executed |
| H | Health | Problem devices, missing drivers, unsigned, device errors, inconsistencies | Age alone never produces a finding |
| I | Online discovery | Official sources only; no automatic download or install | Every link's host is in the shipped catalog |
| J | Reporting | Inventory, problems, backup, install, cleanup, health as CSV, JSON, TXT | Each format parses and holds the same records |
| K | CLI | `inventory usb other backup restore install cleanup health report`, help, exit codes, JSON output, dry run | CLI tests per command |

## Non-functional

- Windows 11, Windows PowerShell 5.1, no third-party runtime dependencies.
- Inventory of a typical PC in under 10 seconds (probes: about 5 s of queries).
- GUI stays responsive during long operations.
- Works without elevation for read-only features and single-package export.
- No network access except when the user opens a source link or asks for an online search.
- No machine-specific paths in code.

## Out of scope

- Flashing, EDL (Sahara/Firehose) or Preloader protocol operations.
- Downloading or installing drivers from the internet automatically.
- Editing, signing or creating INF packages; disabling driver signature enforcement.
- Disabling or removing devices; `pnputil /force`.
- Offline image servicing, remote machines, telemetry.

## Open decisions

None. Decisions are recorded in Architecture.md.
