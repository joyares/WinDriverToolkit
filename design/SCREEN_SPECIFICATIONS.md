# WinDriver Toolkit — Screen Specifications (All 12 Screens)

**Visual Baseline:** Direction 1 — Modern Windows 11 Fluent-Inspired (`Light` and `Dark` themes via `COLOR_TOKENS.md`).  
**Minimum Window:** `1280 × 720` logical pixels (scalable 100%–200% DPI).  
**Reference Data:** Windows 11 Pro `10.0.26300` (x64), Surface Laptop 3, `170` third-party packages, `390` device entries (`259` present), `105` unlinked packages, `19` duplicate original INF names, `2` problem devices, `2.96 GB` DriverStore.

---

## Screen 1: Dashboard (`DashboardView.xaml`)
- **Purpose:** Instant system posture summary and one-click routing to problems, backups, and maintenance.
- **Layout:**
  - **Optional Top `InfoBar`:** Appears if an interrupted operation log was found on launch (Warning, `"Last operation did not finish — system state will be re-read"`), or if running unelevated when elevated tasks are requested.
  - **Row 1 — 4 KPI Cards (`Card.Kpi`, equal width):**
    1. `170` — Third-Party Packages (Icon: Package, Accent Blue) → jumps to Inventory (`Third-Party`)
    2. `390` — Total Devices (`259 present`, Icon: Chip) → jumps to Inventory (`All Drivers`)
    3. `2` — Problem Devices (`1 error, 1 disabled`, Icon: ErrorBadge, Red) → jumps to Health Check
    4. `105` — Unused Candidates (`19 duplicate INFs`, Icon: Broom, Amber) → jumps to Cleanup
  - **Row 2 — Two-Column Split (`60% / 40%`):**
    - *Left Card — System & Driver Store Summary:* Windows version/build/arch (`Windows 11 Pro 10.0.26300 · x64`), PowerShell (`5.1.26100.10248`), DriverStore size (`2.96 GB`), Elevation status pill (`Standard User` + `Restart as Admin` button or `Administrator`), Last inventory scan duration (`3.8 s`), PnPUtil capability (`XML + Links Available`).
    - *Right Card — Backup Readiness & Quick Actions:* Total verified backups, latest backup timestamp & disk free space (e.g., `D:\ — 11.9 GB free`), warning if backup folder has incomplete manifests. Quick buttons: `Backup All Third-Party`, `Run Health Check`, `Install Driver INF`.
  - **Row 3 — Recent Activity Card:** Compact table (`Timestamp | Action | Target | Outcome badge | Log ID`) showing the last 6 engine operations (exports, dry runs, installs, cancelled plans). Clickable link `View full log folder`.

---

## Screen 2: USB Drivers (`UsbDriversView.xaml`)
- **Purpose:** Dedicated Android OEM and USB device/driver workbench.
- **Toolbar:** Segmented tabs (`All Android | ADB & Fastboot | EDL / Preloader | Generic USB`), Vendor `ComboBox` (`All`, `Google (18D1)`, `Samsung (04E8)`, `Xiaomi/Redmi/POCO (2717)`, `Qualcomm (05C6)`, `MediaTek (0E8D)`, `Vivo/iQOO (2D95)`, `OPPO/Realme (22D9)`, `OnePlus (2A70)`, `Motorola (22B8)`, `Nothing`), Status `ComboBox` (`All | Active | Disconnected`), `Rescan USB (F5)` button (important for brief EDL `9008` / Preloader `2000` connections), and `Watch Mode (3 s)` toggle.
- **DataGrid Columns:** Checkbox | Device / Interface Name | OEM Category | Mode (`ADB`, `Fastboot`, `EDL`, `Preloader`, `MTP/WPD`) | Confidence badge (`High`, `Medium`, `Low`) | Published INF (`Font.Mono`) | VID:PID (`Font.Mono`) | State (`Active` / `Disconnected`) | Signer (`WHQL` / `Self-Signed` / `Unsigned`) | Risk badge.
- **Right Docked Inspector:** Displays selected device's `DriverDetails` view (see Screen 4), highlighting compatible ID signature (e.g., `USB\Class_FF&SubClass_42&Prot_01`) and why the confidence score was assigned.
- **Bottom Action Bar (visible on multi-select):** `Export Selected Packages`, `Search Official Vendor Support`.

---

## Screen 3: Other Drivers (`OtherDriversView.xaml`)
- **Purpose:** Browse and audit all non-Android Windows hardware classes.
- **Layout:** Left slim Category Pill List (or top wrapping filter chips) covering all 13 PRD categories plus `All`: `Network`, `Virtual/VPN`, `Bluetooth`, `Printer/Scanner`, `Audio`, `Graphics`, `Display/Monitor`, `Chipset/System/ACPI`, `Storage`, `Camera`, `Input/HID`, `Security`, `Other`. Each chip displays live count.
- **DataGrid Columns:** Checkbox (disabled for `PROTECTED`) | Device Name | Category | Provider | Published INF | Original INF | Version | Date | Signer | Status | Risk badge.
- **Right Docked Inspector:** Same reusable `DriverDetails` control.
- **Notice:** Active network drivers include a subtle inline tooltip/note in the inspector reminding users to keep an offline export before modifying `Net` packages.

---

## Screen 4: Driver Details (`DriverDetailsPanel.xaml` + Full-View Mode)
- **Purpose:** Complete read-only technical inspection for every field required by PRD Requirement D. Appears as the docked right-hand inspector (`320–400 px`) on Inventory, USB, Other, Cleanup, and Health screens, and can expand to a full-width detail view via an Expand icon.
- **Header:** Setup-class icon, Friendly Name, `oem42.inf` (`Font.Mono`), Risk badge (`SAFE` / `CAUTION` / `PROTECTED` + tooltip rule reason), and Expand/Close icon buttons.
- **Sections (Scrollable, copy icon beside every technical string):**
  1. **Package Identity:** Published INF (`oem42.inf`), Original INF (`android_winusb.inf`), Provider (`Google, Inc.`), Manufacturer, Setup Class, Driver Date, Version (`11.0.0.0`), Driver Section (`Android.NTamd64`), Backup Availability (`Backed up 2026-12-20` or `Not backed up`).
  2. **Signature & Integrity:** Signer name (e.g., `libwdi` self-signed or Microsoft WHQL), Catalog validation status (`Valid`, `Self-Signed — may not validate on other PCs`, `Unsigned`, `Unavailable`).
  3. **Device Identifiers:** Hardware IDs list (`Font.MonoSmall` chips with Copy All), Compatible IDs, Instance ID (`Unavailable` if missing).
  4. **Associations & Risk Analysis:** Active/Disconnected state, list of linked device nodes (clickable), Extension driver reference (`Yes`/`No`), Service Start type (`Boot-start 0` flagged if applicable), exact rule explanation for Risk tier.
- **Sticky Footer:** `Export Backup` (`Btn.Primary`), `View Cleanup Plan` (`Btn.Secondary`, disabled when `PROTECTED`), hyperlink `Search Driver Online`.

---

## Screen 5: Backup & Restore (`BackupRestoreView.xaml`)
- **Purpose:** Export all or selected third-party packages with SHA-256 verification and restore verified backups.
- **Top Segmented Tabs:** `Create Backup` | `Backup History & Restore`.
- **Create Backup Tab:**
  - Mode selector radio cards: `All Third-Party Packages (170)` (requires Admin) vs `Selected Packages` (works unelevated for single exports).
  - Destination folder row: Editable path + `Browse...` button + live disk space readout (`D:\ Backups — 11.9 GB free vs ~2.96 GB max estimate`).
  - Selectable package table (when `Selected Packages` chosen) with search and Risk badge.
  - Action footer: `Verify Space & Create Backup` (`Btn.Primary`). Progress shows per-package export → SHA-256 hash → `manifest.json` written last → verification complete.
- **Backup History & Restore Tab:**
  - `DataGrid`: Backup ID / Timestamp | Source OS Build | Package Count | Total Size | Integrity Badge (`VERIFIED` green / `INCOMPLETE` red — missing `manifest.json` / `TAMPERED` red — hash mismatch) | Path.
  - Selecting a backup loads a bottom/right **Manifest Inspector** listing exported packages, original INFs, versions, and catalog signature status.
  - Actions: `Verify Integrity`, `Restore Selected...` (opens Plan Preview Modal with optional checkbox `"Attempt immediate install (/install)"` — notes published `oem#.inf` names may change on restore), `Open Folder`. Incomplete/tampered backups disable `Restore`.

---

## Screen 6: Driver Installation (`InstallView.xaml`)
- **Purpose:** Safe browse, recursive INF scan, exact command preview, and sequential installation.
- **Step 1 — Source Selection Card:** `Browse INF File...` button, `Browse Folder...` button, checkbox `Scan subfolders recursively`, and `Scan Source` action.
- **Step 2 — Scan Results Table (Selectable):** Checkbox | INF Filename (`Font.Mono`) | Relative Path | Provider | Class | Version | Arch | Signature Badge (`WHQL`, `Self-Signed`, `Unsigned` warning) | Matching Present Devices (`0`, `1`, etc.).
- **Step 3 — Options & Plan Preview Bar:** Optional checkbox `Install immediately on matching devices (/install)`. Shows summary (`"2 INF packages selected — requires Administrator"`). Clicking `Preview Install Plan` opens the shared **Plan Preview Modal** listing every exact `pnputil /add-driver "<path>" [/install]` command.
- **Execution & Result State:** Sequential progress bar (`Installing 1 of 2: android_winusb.inf`), `Cancel after current package` button, live status badges per row, and **Reboot Notice Banner** if engine returns `RebootRequired` (exit code `3010`).

---

## Screen 7: Driver Cleanup (`CleanupView.xaml`)
- **Purpose:** Safely inspect and remove unused third-party packages without breaking Windows.
- **Safety Header `InfoBar`:** Always visible — states `"Cleanup never uses /force or /uninstall. PROTECTED packages cannot be selected. Verified recovery backup runs automatically before removal."` If PnPUtil device links failed to load, entire execution is disabled with an Error `InfoBar`.
- **Filter Tabs:** `All Candidates` | `Unused (No Device) (105)` | `Superseded Candidates (19)` | `Disconnected Associations`. *(Note: older versions are labeled `"Superseded candidate"`, never `"Outdated"`.)*
- **DataGrid Columns:** Checkbox (disabled + lock icon for `PROTECTED`) | Published INF | Original INF | Provider | Class | Version | Assoc. Devices Count | Status Note (`Unlinked`, `Superseded candidate`, `Extension ref`) | Risk Badge (`SAFE`, `CAUTION`, `PROTECTED`).
- **Right Docked Inspector:** Shows exact reason for Risk classification (e.g., `"Inbox package"`, `"Class: System"`, `"Present device bound: Intel Wi-Fi 6 AX201"`, or `"Third-party, no device association verified"`).
- **Sticky Bottom Action Bar:** Selection summary (`"Selected: 3 SAFE, 1 CAUTION · 0 PROTECTED"`) + `Dry Run Preview` (`Btn.Secondary`) + `Build Cleanup Plan` (`Btn.Primary`). Clicking opens **Plan Preview Modal** (with per-package acknowledgement required for any `CAUTION` row).

---

## Screen 8: Driver Health Check (`HealthCheckView.xaml`)
- **Purpose:** Diagnose driver errors, missing drivers, signing issues, and metadata inconsistencies.
- **Top Strip:** `Refresh Health Check` button + summary chips (`Total Findings`, `Missing (Code 28)`, `Errors`, `Unsigned / Self-Signed`, `Inconsistencies`, `Informational (Code 22)`). Explicit caption: `"Driver age alone never produces a health finding."`
- **Findings DataGrid:** Severity Badge (`Error`, `Warning`, `Info`) | Finding Type (`Missing Driver`, `Device Error`, `Unsigned`, `Inconsistency`) | Device / Package | Problem Code (`Code 28`, `Code 10`, `Code 22`) | Published INF | Signer / Note | Recommended Action.
- **Right Inspector:** Detailed explanation of the finding, raw device/package identifiers, exact recommended next step, and contextual buttons: `Search Official Source` (`OnlineDiscoveryView`), `Install Driver INF` (`InstallView`), or `Inspect Details`.

---

## Screen 9: Online Driver Discovery (`OnlineDiscoveryView.xaml`)
- **Purpose:** Help technicians locate official vendor driver portals safely—**zero scraping, zero automatic download or install**.
- **Top `InfoBar.Info`:** `"All links open in your default browser and come exclusively from the verified local allowlist (HTTPS only). No downloads run inside WinDriver Toolkit."`
- **Search & Filter Row:** Search box (by brand, hardware ID, or PC maker), Category pills (`Windows Update First`, `PC Manufacturers`, `Chipset & GPU`, `Network & Audio`, `Android OEMs`).
- **Suggested for This PC Section:** Automatically highlights matching vendors detected in current snapshot (e.g., **Windows Update**, **Microsoft Surface**, **Intel**, **Realtek**, plus any detected Android OEM).
- **Catalog Card Grid (3 columns at 1920 px, 2 columns at 1280 px):** Each card shows Vendor Name, Category badge, verified HTTPS domain chip (`support.lenovo.com`, `dl.google.com`, etc.), brief note, and `Open Official Page ↗` (`Btn.Secondary`).

---

## Screen 10: Reports (`ReportsView.xaml`)
- **Purpose:** Export structured, auditable reports in CSV, JSON, or TXT.
- **Configuration Card:**
  - Report Type (radio cards): `Inventory`, `Problems`, `Backups`, `Installs`, `Cleanup`, `Health`.
  - Format selector: `CSV` (with inline note: `"Formula-injection protected"`), `JSON`, `TXT`.
  - Destination folder: Path input + `Browse...`.
  - Privacy checkbox: `Redact device serial numbers from instance IDs` (default: checked).
  - Primary Action: `Generate Report`.
- **Preview & History Card:** After generation, displays green `InfoBar.Success` with exact file path, record count, `Open File`, and `Open Containing Folder` buttons. Recent generated reports table below.

---

## Screen 11: CLI Console (`CliConsoleView.xaml`)
- **Purpose:** Transparent bridge to `wdt.ps1` for technicians who prefer scripts, JSON output, or verifying exact commands.
- **Layout (Split Vertical):**
  - **Top Command Builder Card:** Dropdowns for Command (`inventory`, `usb`, `other`, `backup`, `restore`, `install`, `cleanup`, `health`, `report`), Flags (`-Json`, `-DryRun`, `-Verbose`, command-specific options), generated command line (`Font.Console`, read-only with `Copy`), and `Run Command` (`Btn.Primary`) / `Clear Output` (`Btn.Subtle`).
  - **Main Output Terminal Panel:** Dark surface (`Brush.Bg.Console = #1E1E1E` / `#141414`), `Type.Console` monospace text, exit code badge (`Exit 0: Success`, `Exit 5: Blocked by safety rules`, `Exit 9: Plan is stale`, `Exit 3010: Reboot required`), toggle between formatted output and raw JSON, and `Copy Output` / `Save Output...` buttons.
- *Security rule:* Executes only via argument arrays against the fixed `wdt.ps1` path—never raw arbitrary `Invoke-Expression` strings.

---

## Screen 12: Settings (`SettingsView.xaml`)
- **Purpose:** Manage appearance, paths, defaults, safety display preferences, and diagnostics.
- **Grouped Fluent Settings Cards (single scrollable column, `MaxWidth="820"`):**
  1. **Appearance:** Theme selector (`Light`, `Dark`, `Match Windows`), Sidebar default (`Expanded`, `Collapsed`), Default table density (`Comfortable` 38 px / `Compact` 32 px).
  2. **Storage & Paths:** Default Backup directory (`%ProgramData%\WinDriverToolkit\Backups` or custom), Default Report export folder, Log folder (`%LOCALAPPDATA%\WinDriverToolkit\Logs` with `Open Logs Folder`).
  3. **Safety & Policy (Read-Only Locked):** Displays active protection rules version and `"Protection rules can only be tightened, never weakened."` Toggle for `Optional System Restore Point before changes (when System Protection is enabled)`.
  4. **Privacy & Diagnostics:** Toggle `Redact serial numbers in reports by default`, Engine capability summary (PnPUtil version, DISM version, XML fallback status, Elevation mode), and `About WinDriver Toolkit`.
