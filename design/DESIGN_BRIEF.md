# WinDriver Toolkit — Design Brief

**Status:** Approved for Phase 3–6 (Direction 1: Modern Windows 11 Fluent-Inspired)  
**Platform:** Windows 11 Desktop (PowerShell 5.1, .NET Framework 4.8.1, WPF / XAML)  
**Project Root:** `D:\laragon\www\WinDriverToolkit`  
**Reference Environment:** Windows 11 Pro 10.0.26300 (x64), Surface Laptop 3 — 170 third-party packages, 390 device entries (259 present), 105 unlinked packages, 19 duplicate original INF names, 2 problem devices, 2.96 GB DriverStore.

---

## 1. Product Vision & Goals

WinDriver Toolkit is a native Windows 11 driver management and maintenance utility designed to inspect, classify, back up, restore, install, audit, and safely remove Windows and Android OEM USB drivers through a unified GUI (WPF) and CLI (`wdt.ps1`) backed by a single PowerShell `WDT` engine.

### Core Goals
1. **Complete visibility in under 10 seconds:** Surface third-party and inbox packages, device bindings, Android OEM USB modes, signatures, and device problems using PnPUtil XML with CIM fallback.
2. **Fail-closed safety by design:** Prevent accidental removal of boot, storage, system, security, or active USB controller drivers. Every mutating action passes through one deterministic pipeline: `New-*Plan` → Preview → Confirmation → Elevation Check → Re-read & Compare → Verified Recovery Export → Sequential Execution.
3. **Standard-user default:** All read-only inspection, health checks, reports, and single-package exports run unelevated. System-changing actions offer explicit `Restart as Administrator`.
4. **Zero-guesswork transparency:** Missing fields display as `Unavailable`, exact `pnputil` commands are previewed before running, and backup verification uses SHA-256 manifests plus catalog signature checks.
5. **Responsive native UX:** Heavy `pnputil` / CIM work runs in a PowerShell 5.1 runspace pool with progress pushed via a thread-safe queue and `DispatcherTimer` so the WPF UI stays responsive.

### Out of Scope (v1)
- Device flashing, EDL (Sahara/Firehose), or Preloader protocol operations.
- Automatic downloading or silent installation of drivers from the internet.
- Editing, signing, or creating INF packages, or disabling driver signature enforcement.
- Removing or disabling device nodes; `pnputil /force` or `/uninstall` in normal cleanup.
- Offline image servicing, remote machine management, or telemetry.

---

## 2. User Personas

### Persona A — Android Service Technician (Primary)
- **Context:** Services Xiaomi/Redmi/POCO, Samsung, Google, Vivo/iQOO, OPPO/Realme, OnePlus, Nothing, and Motorola devices on Windows 11.
- **Pain Points:** Conflicting USB drivers (`libwdi`, WinUSB, legacy ADB), transient EDL (`05C6:9008`) / Preloader (`0E8D:2000`) interfaces, broken fastboot detection, and messy driver stores across many phones.
- **Needs:** Instant Android VID/PID + interface classification with confidence ratings, manual rescan / watch mode, rapid INF folder scanning, and safe backup/cleanup without killing the PC's USB host controllers.

### Persona B — Windows Power User / IT Maintainer (Secondary)
- **Context:** Maintains personal or workshop Windows 11 PCs before/after OS feature updates.
- **Pain Points:** Bloated DriverStore (multiple superseded versions), missing drivers (Code 28), disabled/error devices (Code 22 / 10 / 43), and opaque `pnputil` text output.
- **Needs:** Verified offline third-party driver backups, clean health diagnostics, direct links to official OEM support pages, and auditable CSV/JSON/TXT reports.

---

## 3. Core User Journeys

| Journey | Entry Point | Happy Path | Safety Gate |
|---|---|---|---|
| **J1: Inspect & Diagnose** | Launch → Dashboard | Background inventory loads → click `Problem Devices` KPI → Health Check lists Code 28/10/43 & unsigned drivers → open official vendor link | HTTPS-only allowlisted vendor URLs |
| **J2: Android USB Audit** | Sidebar → USB Drivers | Filter by brand or interface (ADB/Fastboot/EDL/Preloader) → inspect HWID, signer, confidence → export selected OEM package | Rescan button for transient EDL/Preloader devices |
| **J3: Backup & Verify** | Sidebar → Backup & Restore | Select All or specific `oem#.inf` packages → check free disk space → export → hash → write `manifest.json` last → verify | Incomplete folders without `manifest.json` cannot be restored |
| **J4: Install INF / Restore** | Sidebar → Install or Backup | Browse single INF or recursive folder → review selectable scan table → preview exact `pnputil /add-driver` command → execute | Elevation check; preview must match executed items |
| **J5: Safe Cleanup** | Sidebar → Cleanup | Review unlinked/superseded candidates → select `SAFE` or `CAUTION` rows → Dry-Run Plan Preview → confirm → auto-export verified recovery → execute | `PROTECTED` rows disabled & unselectable; `CAUTION` needs per-package ack; no `/force` |
| **J6: CLI Automation & Reporting** | Sidebar → CLI Console / Reports | Copy or run `wdt.ps1` command preview → inspect JSON/text output → export CSV/JSON/TXT report | CSV formula-injection neutralization (`= + - @` prefixed) |

---

## 4. Functional Requirements Coverage

| Module | Requirement Summary | Primary Screen(s) |
|---|---|---|
| A. Dashboard | Win11 build/arch, admin badge, device/package counts, problem devices, missing drivers, unused candidates, backup stats, recent activity | Dashboard |
| B. USB Drivers | Classify ADB/Fastboot + 10 Android OEMs + Other Android with confidence (`High`, `Medium`, `Low`) | USB Drivers |
| C. Other Drivers | 13 categories: Network, Virtual/VPN, Bluetooth, Printer/Scanner, Audio, Graphics, Display/Monitor, Chipset/System/ACPI, Storage, Camera, Input/HID, Security, Other | Other Drivers |
| D. Inventory | Published INF, Original INF, Name, Manufacturer, Provider, Version, Date, Class, HWIDs, Instance ID, Status, Signer, Active/Disconnected, Backup Availability | Driver Details, USB/Other tables |
| E. Backup & Restore | Export all/selected 3rd-party packages, `manifest.json` SHA-256 verification, restore with optional `/install`, backup history | Backup & Restore |
| F. Installation | Browse single INF or recursive folder, selectable scan preview, exact command preview, sequential install, reboot notice | Driver Installation |
| G. Cleanup | Unused packages, superseded candidates, disconnected associations, Dry Run, confirmation, recovery export, log | Driver Cleanup |
| H. Health Check | Missing drivers (Code 28), device errors (non-zero; Code 22 informational), unsigned/self-signed, package inconsistencies; age alone never flags | Driver Health Check |
| I. Online Discovery | Official vendor catalog only (Windows Update first + 13 OEMs); no scraping, auto-download, or auto-install | Online Driver Discovery |
| J. Reports | Inventory, Problems, Backups, Installs, Cleanup, Health in CSV, JSON, TXT with optional serial-number redaction | Reports |
| K. CLI | `inventory`, `usb`, `other`, `backup`, `restore`, `install`, `cleanup`, `health`, `report`, exit codes `0..10` and `3010`, `-Json`, `-DryRun` | CLI Console |

---

## 5. UX Principles

1. **Native Windows 11 Craft:** Direction 1 adopts a calm, Fluent-inspired desktop aesthetic (soft Mica-like neutral layering, 8 px card radii, crisp 1 px hairline borders, Segoe UI Variable typography) built strictly with native WPF controls.
2. **Color-Independent Risk Communication:** `SAFE`, `CAUTION`, and `PROTECTED` always pair color with distinct vector icons (shield check, warning triangle, padlock), uppercase labels, and interactive lockouts (`IsEnabled="False"` checkboxes on `PROTECTED`).
3. **Progressive Technical Density:** Top-level dashboards stay scannable (4 KPI cards + clear status banners), while tables and the docked right-hand Driver Detail Inspector expose dense monospace metadata (`oem42.inf`, `android_winusb.inf`, `USB\VID_18D1&PID_4EE2&MI_01`).
4. **Explicit Unknowns & Honest Copy:** Never fabricate missing metadata or call an older driver "outdated" by date alone—use `"Superseded candidate"`.
5. **Reversible & Safe Workflows:** Preview before commit; cancel cleanly between packages (never killing an in-flight `pnputil.exe` or `dism.exe` process).
6. **Accessible & DPI-Resilient:** Full keyboard navigation, AutomationProperties names for screen readers, WCAG AA contrast in both Light and Dark themes, and clean scaling from 100% to 200% DPI (`1280×720` minimum window).

---

## 6. Selected Visual Direction

**Direction 1 — Modern Windows 11 Fluent-Inspired**
- Balanced native Windows 11 desktop shell with persistent left sidebar (`220 px`, collapsible to `56 px`), top global utility header (`52 px`) displaying OS build, elevation badge, `Restart as Administrator`, and search box.
- Both **Light** and **Dark** themes are specified in `COLOR_TOKENS.md` and switch cleanly via merged WPF `ResourceDictionary` swapping at runtime.
- Chosen over Direction 2 (dark-only technical admin) and Direction 3 (ultra-compact Sysinternals grid) for superior first-time usability, native Windows 11 familiarity, clean visual hierarchy, and comfortable readability across long inspection sessions.

---

## 7. Safety-Critical Interaction Summary

| Hazard | UX Control |
|---|---|
| Accidental deletion of critical system/boot/USB controller driver | `PROTECTED` rows have disabled checkboxes, padlock badge, tooltip explaining exact rule matched, and engine-level rejection (exit code `5`). |
| Removing an in-use or extension driver | `CAUTION` badge + yellow alert banner + explicit per-package acknowledgement checkbox inside confirmation modal. |
| Stale plan (`oem#.inf` reused between preview and execute) | Plan ID hash displayed in preview; engine re-reads live state and aborts with "Plan Stale — Rebuild Required" (exit code `9`). |
| Unverified or tampered backup restore | SHA-256 + catalog verification runs before restore button enables; missing `manifest.json` locks row as `Incomplete`. |
| Unelevated system-changing attempt | In-context `Requires Administrator` banner with `Restart as Administrator` action; read-only actions remain usable. |
| Network driver removal losing internet | Highlighted recovery note reminding technician that offline export is created before any removal. |
