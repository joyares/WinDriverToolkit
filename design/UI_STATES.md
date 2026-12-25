# WinDriver Toolkit — UI States Specification

Every data-driven screen implements all required states below using consistent Fluent-inspired patterns from `COMPONENT_LIBRARY.md`.

---

## 1. State Matrix Across Core Screens

| State | Visual Pattern | Behavior & Copy Rules |
|---|---|---|
| **Loading (Initial)** | Centered subtle indeterminate `ProgressRing` / `ProgressBar` + skeleton-tone card outlines (`Brush.Bg.SurfaceAlt`) inside content area | Copy explains live action (e.g., `"Reading PnPUtil XML inventory (typically 3–5 s)..."`). Sidebar stays usable; Dashboard title renders immediately. |
| **Refreshing (In-Place)** | Slim `2 px` accent indeterminate bar directly below Top Header Bar + existing table rows dimmed to `0.7` opacity | Prevents jarring layout flicker while rescanning. Status Bar updates with elapsed seconds. |
| **Empty (No Data)** | Centered `56×56` tinted circle with `28 px` glyph, `Type.SectionTitle`, 1-sentence explanation, and primary action button | Example (USB): `"No Android USB devices detected right now. Connect a phone in ADB, Fastboot, EDL, or Preloader mode and rescan."` + `Rescan USB`. |
| **Empty (Filtered)** | Compact centered notice inside DataGrid viewport | `"No drivers match your current search or filter."` + `Clear Filters` button (`Btn.Secondary`). |
| **Success** | Persistent `InfoBar.Success` (or `4 s` toast for minor actions like Copy / Report saved) | Includes outcome count, verified backup path when relevant, and actionable shortcut (`Open Folder`, `View Log`). |
| **Warning** | `InfoBar.Warning` (amber background/border, triangle glyph) | Used for: `CAUTION` items selected, `Self-Signed` (`libwdi`) packages, incomplete backup folders, or interrupted prior-session logs. Never auto-dismissed. |
| **Error** | `InfoBar.Error` (red background/border, ErrorBadge glyph) or inline error panel replacing failed view | Names exact failure, exit code (e.g., `Exit 8: Verification failed`, `Exit 9: Plan is stale`), and concrete recovery button (`Retry`, `Rebuild Plan`, `Open Log Folder`). Never swallows exceptions. |
| **Requires Administrator** | `InfoBar.AdminRequired` (blue-amber shield banner) or centered panel for strictly elevated views | Explains what remains usable unelevated (`"Read-only browsing works as Standard User"`) + primary button `Restart as Administrator`. |
| **Confirmation (Modal)** | Scrim overlay (`Brush.Bg.Overlay`) + Level 2 modal card | Lists exact targets, `Plan ID`, command preview, recovery guarantee, and required `CAUTION` acknowledgement checkboxes. `Cancel` receives initial focus. |
| **Disabled Safety Lock** | Row checkbox replaced/overlaid with lock glyph (`Opacity 0.55`), tooltip explains rule | Applied to all `PROTECTED` packages in Cleanup and `INCOMPLETE`/`TAMPERED` backups in Restore. |
| **Reboot Required** | Prominent `InfoBar.Warning` / result banner after `Install`, `Restore`, or `Cleanup` returns `3010` | `"Changes completed. Restart Windows to finish applying driver updates."` with `Close` (never forces an automatic reboot). |

---

## 2. Screen-Specific State Highlights

- **Dashboard:**
  - *Loading:* Shows `—` placeholders inside KPI cards with subtle shimmer opacity until snapshot resolves.
  - *Interrupted log detected:* Top warning `InfoBar` with `View Interrupted Log` and `Dismiss`.
- **USB Drivers:**
  - *Watch Mode Active:* Small pulsing accent dot pill (`"Watching every 3 s — Stop"`).
- **Backup & Restore:**
  - *Insufficient Disk Space:* Blocks `Create Backup` with inline `InfoBar.Error` showing required vs available space (`D:\ — 11.9 GB free`).
  - *Tampered/Incomplete Backup:* Red `TAMPERED` or `INCOMPLETE` badge; `Restore` disabled with tooltip explaining SHA-256 mismatch or missing `manifest.json`.
- **Driver Cleanup:**
  - *Missing Device Associations (PnPUtil XML fallback failed):* Entire execution disabled with `InfoBar.Error`: `"Device-to-package links could not be read safely. Cleanup is disabled to protect this PC."`
  - *Stale Plan:* Modal halts execution, displays `Exit 9: System state changed since preview`, primary action swaps to `Rebuild Plan`.
- **Driver Installation:**
  - *Unsigned Package Detected:* Inline warning badge + warning line inside Plan Preview noting Windows enforces driver signing and toolkit never bypasses it.
- **Health Check:**
  - *Zero Issues Found:* Positive green empty state: `"No missing drivers, device errors, unsigned packages, or inconsistencies found."`
- **Online Driver Discovery:**
  - *Invalid / Off-Catalog URL attempt:* Blocked silently with info message (strict allowlist enforcement).
- **CLI Console:**
  - *Non-zero Exit Code:* Displays red/amber exit-code pill beside output header matching `CLI_Reference.md` (`0`, `1–10`, `3010`).

---

## 3. Standard Error Message Template

All user-facing errors follow a 3-part structure:
1. **What happened** (concise bold title): e.g., `"Backup verification failed"`
2. **Why / Detail** (with code): e.g., `"SHA-256 hash mismatch on androidwinusb.cat (Exit code 8). This backup cannot be restored."`
3. **Next step** (button/link): `[Open Backup Folder]` `[View Log]`
