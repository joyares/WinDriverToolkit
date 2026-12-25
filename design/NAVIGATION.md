# WinDriver Toolkit — Navigation Architecture

---

## 1. Persistent Shell Layout

```text
┌──────────────┬────────────────────────────────────────────────────────────┐
│              │  Top Header Bar (52 px)                                    │
│              │  [Title/Subtitle] [Elevation Pill] [Restart Admin] [Search]│
│  Left        ├────────────────────────────────────────────────────────────┤
│  Sidebar     │  Global InfoBar Strip (0 px hidden or Auto when active)    │
│  (220 px     ├────────────────────────────────────────────────────────────┤
│   or 56 px   │                                                            │
│   collapsed) │  Active View Workspace (*)                                 │
│              │  (Single-screen host swapped via ViewModel)                │
│              │                                                            │
│              ├────────────────────────────────────────────────────────────┤
│              │  Status Bar (28 px)                                        │
│              │  [Snapshot time] | [Engine status] | [Active task/progress]│
└──────────────┴────────────────────────────────────────────────────────────┘
```

---

## 2. Sidebar Navigation Items (Exact Order)

| # | Group | Label | Icon | Target Screen | Shortcut |
|---|---|---|---|---|---|
| 1 | Primary | Dashboard | Home | `DashboardView` | `Ctrl+1` |
| 2 | Primary | USB Drivers | USB | `UsbDriversView` | `Ctrl+2` |
| 3 | Primary | Other Drivers | Devices | `OtherDriversView` | `Ctrl+3` |
| 4 | Primary | Inventory | List | `InventoryView` (host to `DriverDetails` inspector) | `Ctrl+4` |
| 5 | Operations | Backup & Restore | History | `BackupRestoreView` | `Ctrl+5` |
| 6 | Operations | Install | Download | `InstallView` | `Ctrl+6` |
| 7 | Operations | Cleanup | Delete/Broom | `CleanupView` | `Ctrl+7` |
| 8 | Operations | Health Check | Heartbeat | `HealthCheckView` | `Ctrl+8` |
| 9 | Utilities | Online Sources | Globe | `OnlineDiscoveryView` | `Ctrl+9` |
| 10 | Utilities | Reports | DocumentReport | `ReportsView` | `Ctrl+0` |
| 11 | Utilities | CLI Console | CommandPrompt | `CliConsoleView` | `Ctrl+~` |
| 12 | Footer (Pinned) | Settings | Settings | `SettingsView` | `Ctrl+,` |

*Sidebar Rules:*
- Group dividers are subtle `1 px` `Brush.Border.Subtle` lines (`Margin="12,8,12,8"`) without noisy uppercase section banners, preserving Direction 1's clean Fluent calm.
- `Settings` is pinned at the bottom of the sidebar above the window bottom edge.
- Hamburger toggle button at the top of the sidebar collapses/expands between `220 px` and `56 px`. On widths `< 1320 px`, users can collapse manually; sidebar state persists in user settings.

---

## 3. Contextual Cross-Screen Links

- **Dashboard KPI Cards → Filtered Views:**
  - `Third-Party Packages (170)` → `InventoryView` (tab: `Third-Party`)
  - `Total Devices (390)` → `InventoryView` (tab: `All Drivers`)
  - `Problem Devices (2)` → `HealthCheckView` (filter: `Problems`)
  - `Unused Candidates (105)` → `CleanupView` (filter: `SAFE` candidates)
- **Driver Details Inspector Actions:**
  - `Export Backup` → Opens `BackupRestoreView` pre-selected with the current `oem#.inf`, OR launches quick single-package export dialog.
  - `View Cleanup Plan` → Navigates to `CleanupView` with the package pre-highlighted (disabled if `PROTECTED`).
  - `Search Driver Online` → Navigates to `OnlineDiscoveryView` pre-filtered to the device's vendor ID / manufacturer.
- **Health Check Finding → Fix Path:**
  - `Missing driver (Code 28)` → Links to `OnlineDiscoveryView` (vendor support page) and `InstallView`.
  - `Inconsistent / Missing Package` → Links to `DriverDetails` for the referencing device.

---

## 4. Navigation Behavior & State Preservation

1. **Snapshot Sharing:** Switching between `Dashboard`, `USB Drivers`, `Other Drivers`, `Inventory`, `Cleanup`, and `Health Check` reuses the active in-memory snapshot without re-running `pnputil`. Only clicking **Refresh / Rescan** (`F5`) or completing a mutating operation invalidates and refreshes the snapshot.
2. **Filter & Scroll Memory:** Returning to a list screen preserves the user's last search query, tab selection, and column sort order for the current session.
3. **Active Operation Guard:** If a background mutation (`backup`, `restore`, `install`, `cleanup`) is running, navigating to read-only views is allowed while a persistent slim progress bar remains visible in the Status Bar (`Row 3`). Starting a second mutating operation is blocked (named mutex + UI button disabled).
4. **Global Search (`Ctrl+F`):** In the top header bar, typing searches across the active table if the current screen is a list/inventory screen, or offers a quick jump to `InventoryView` pre-filtered with the search term if invoked from `Dashboard`, `Settings`, or `Reports`.
5. **Elevation Restart Flow:** Clicking `Restart as Administrator` shows a brief confirmation noting unsaved filter state will reset, then spawns the elevated process with `-NoProfile` from the verified install directory (refusing or warning if the folder is writable by non-administrators per `Security.md`).
