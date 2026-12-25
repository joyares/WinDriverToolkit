# WinDriver Toolkit — Interaction Specifications

All workflows honor the single `WDT` engine pipeline (`New-*Plan` → Preview → Confirmation → Elevation Check → Re-read & Compare → Recovery Export → Execute) and PowerShell 5.1 runspace-pool execution.

---

## 1. Navigation & Window Behavior
- Single-click sidebar items swap the active view immediately using cached in-memory inventory data.
- `F5` triggers a fresh background snapshot scan; active tables retain existing rows dimmed at `0.7` opacity while a slim indeterminate progress bar appears under the header.
- Pressing `Ctrl+1` through `Ctrl+0`, `Ctrl+~`, or `Ctrl+,` jumps straight to the corresponding screen.
- Resizing below `1360 px` automatically allows the right Inspector to collapse into a toggleable drawer (`Show Inspector` button in toolbar) so tables remain legible down to `1280×720`.

---

## 2. Search, Filtering, Sorting & Pagination
- **Debounced Search (`200 ms`):** Global search (`Ctrl+F`) filters case-insensitively across `Name`, `Published INF`, `Original INF`, `Provider`, `Class`, `Hardware IDs`, and `Instance ID`. Empty results show an inline Clear Filters action.
- **Composable Filters:** Segmented tab + Vendor/Category dropdown + Risk/Status dropdown combine with logical `AND`.
- **Sorting:** Click column header to toggle Ascending / Descending (third click resets to default sort: `Risk` severity or `Name`). Versions sort semantically by numeric tuple (`10.0.26300` > `6.1.7600`), never naive ASCII string order.
- **Virtualization vs Pagination:** Because WPF `DataGrid` with `Recycling` virtualization smoothly renders 170–1,000+ rows natively, inventory grids use **virtualized continuous scroll** with a live footer count (`Showing 42 of 170 packages · 2 selected`). Large CLI JSON logs or report previews truncate display past `1,000` lines with a `Show All / Export` option.

---

## 3. Multi-Select Actions
- `Space` toggles the checkbox of the focused row; `Shift+Click` selects a contiguous range; `Ctrl+A` selects all **selectable** rows in the current filter view.
- **Safety Exclusion:** `PROTECTED` rows are skipped automatically during `Ctrl+A` and header "Select All" toggles. Attempting to click a locked `PROTECTED` checkbox displays a subtle tooltip (`"Protected — cannot be removed"`) and never increments selection count.
- **Contextual Selection Bar:** Appears above or below the table whenever `SelectedCount > 0`, showing exact counts (`Selected: 3 SAFE, 1 CAUTION`) and bulk action buttons (`Export Selected`, `Build Cleanup Plan`, `Clear Selection`).

---

## 4. Driver Detail Inspection
- Single-clicking any row updates the docked right Inspector instantaneously from the cached snapshot.
- Double-clicking a row (or pressing `Enter`) opens the expanded full-width Driver Detail view (or brings keyboard focus into the Inspector).
- Clicking any inline Copy icon copies the raw value to clipboard and flashes a `1.5 s` checkmark + subtle tooltip `"Copied"`.

---

## 5. Backup Workflow
1. Choose `All Third-Party Packages` or `Selected Packages` and target directory.
2. Engine checks free disk space before exporting; if insufficient, blocks with an actionable Error `InfoBar`.
3. If `All Third-Party` requires elevation and the user is unelevated, display `Requires Administrator` prompt (`Restart as Admin`). Single-package export proceeds unelevated.
4. Background runspace exports one package at a time (`pnputil /export-driver <oem#.inf> <dir>`), computes SHA-256 hashes, writes `manifest.json` **last**, and re-verifies hashes + catalog signature.
5. **Cancellation:** Clicking `Cancel` finishes the currently exporting package, cleans/marks the folder as `Incomplete` (no `manifest.json`), logs the interruption, and refreshes History.
6. **Completion:** Shows Success `InfoBar` with path, count, and `Verify Integrity` shortcut.

---

## 6. Restore Workflow
1. User selects a `VERIFIED` backup in `Backup History & Restore`. (`INCOMPLETE` or `TAMPERED` backups have `Restore` disabled.)
2. Re-runs verification automatically if the backup has not been verified this session.
3. User chooses packages to restore + optional checkbox `"Install on matching present devices (/install)"`.
4. **Plan Preview Modal** lists exact `pnputil /add-driver` commands and notes: `"Published oem#.inf names will change on restore."`
5. Elevation check → Confirm → Sequential restore → Result summary + Reboot notice if exit code `3010`.

---

## 7. Installation Workflow
1. User browses a single `.inf` or folder (optional `Scan subfolders recursively`).
2. Scan lists every discovered `.inf` with Provider, Class, Version, Arch, Signer (`WHQL` / `Self-Signed` / `Unsigned`), and count of matching present devices.
3. User checks desired INFs and clicks `Preview Install Plan`.
4. Modal displays exact command list matching **1-to-1** with what execution will run.
5. Confirm → Elevation check → Execute one INF at a time → Per-row outcome badge (`Installed`, `Already present`, `Failed` with reason) → Reboot notice if needed.

---

## 8. Safe Uninstall / Cleanup Workflow
1. User selects `SAFE` and/or `CAUTION` packages (never `PROTECTED`).
2. User clicks `Dry Run Preview` (read-only simulation) or `Build Cleanup Plan` (`New-CleanupPlan` generates `Plan ID` hash).
3. **Plan Preview Modal** displays:
   - Target table (`oem#.inf`, original INF, version, risk badge, reason).
   - Exact command preview (`pnputil /delete-driver oem#.inf` — **no `/force`, no `/uninstall`**).
   - Recovery step (`"Export and verify affected packages before removal"`).
   - **Explicit `CAUTION` Gate:** Every `CAUTION` package renders a required checkbox (`"I understand <oem#.inf> is associated with a device/extension and confirm removal"`). `Confirm Removal` stays disabled until all are checked.
4. User clicks `Confirm Removal`:
   - Check elevation (offer `Restart as Admin` if unelevated).
   - **Re-read & Compare:** Engine compares fresh snapshot against Plan ID; if any target/association changed, aborts immediately with `"Plan Stale — Rebuild Required"` (exit code `9`).
   - **Recovery Export:** Exports & verifies affected packages; aborts on failure.
   - **Execute:** Deletes one package at a time; stops on first unexpected failure.
   - **Summary:** Reports succeeded/failed/skipped, recovery backup path, and reboot notice if required.

---

## 9. Confirmation Dialogs, Progress & Error Recovery
- **Modal Traps:** Confirmation modals lock background interaction, focus the **safe default (`Cancel`)**, bind `Esc` to Cancel, and **never** map `Enter` directly to destructive removal.
- **Progress Display:** Shows step count (`2 of 5`), current package (`oem42.inf`), determinate `ProgressBar`, elapsed time, and `Cancel after current package` button (clearly labeled so users understand running `pnputil.exe` is never force-killed).
- **Error Recovery:** Every error state names: (a) what failed, (b) plain-language reason + exit code, (c) whether prior steps succeeded, and (d) the exact next action (`Rebuild Plan`, `Restart as Admin`, `Open Log Folder`, or `Retry`). No silent retries for mutating operations.

---

## 10. Keyboard Navigation Map

| Shortcut | Scope | Action |
|---|---|---|
| `Ctrl+1` .. `Ctrl+0` | Global | Navigate to Dashboard .. Reports |
| `Ctrl+~` / `Ctrl+,` | Global | Navigate to CLI Console / Settings |
| `Ctrl+F` | Global | Focus Search bar |
| `F5` | Global | Refresh / Rescan inventory |
| `Tab` / `Shift+Tab` | Global | Cycle focus cleanly (Sidebar → Header → Toolbar → Table → Inspector → Footer) |
| `↑` / `↓` | DataGrid | Move active row & update Inspector |
| `Space` | DataGrid | Toggle row checkbox (skipped if `PROTECTED`) |
| `Ctrl+A` | DataGrid | Select all selectable (`!PROTECTED`) rows |
| `Enter` | DataGrid | Expand Driver Details / Activate focused button |
| `Ctrl+C` | Inspector / Table | Copy focused technical value or row summary |
| `Esc` | Modal / Search / Inspector | Close modal (Cancel), clear search, or collapse drawer |
