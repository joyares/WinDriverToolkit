# WinDriver Toolkit — Design System

**Visual Direction:** Direction 1 — Modern Windows 11 Fluent-Inspired  
**Target Framework:** WPF on .NET Framework 4.8.1 (Windows PowerShell 5.1)  
**Zero Third-Party Dependencies:** Built exclusively with native WPF controls, `ResourceDictionary` tokens, vector `PathGeometry`, and Windows-bundled fonts (`Segoe UI Variable` / `Segoe UI`, `Cascadia Code` / `Consolas`, `Segoe Fluent Icons` / `Segoe MDL2 Assets`).

---

## 1. Design Principles & Spatial Philosophy

- **Layered Surface Hierarchy:** Instead of heavy drop shadows, separate visual planes with subtle neutral tone shifts and crisp `1 px` hairline borders—mirroring Windows 11 Settings and Mica-inspired surfaces.
- **Standard-DPI Logical Units:** All dimensions in XAML use WPF device-independent pixels (`1 px = 1/96 inch`), automatically scaling cleanly at 100%, 125%, 150%, 175%, and 200% Windows 11 display scaling.
- **Consistent 4 px Base Grid:** Every margin, padding, gap, icon frame, and control height aligns to multiples of `4 px` (with `2 px` micro-steps permitted only for thin borders and badge vertical alignment).

---

## 2. Spacing System

| Token Key (XAML) | Value | Usage |
|---|---|---|
| `Space.2xs` | `2` | Micro gaps, stacked badge internals |
| `Space.xs` | `4` | Tight icon-to-text gap, label-to-input helper |
| `Space.sm` | `8` | Standard inline gap, button pair spacing, card inner tight gap |
| `Space.md` | `12` | Table cell padding, toolbar item spacing, sidebar item spacing |
| `Space.lg` | `16` | Default card padding, section gap, panel padding |
| `Space.xl` | `20` | Page header bottom margin, major vertical spacing |
| `Space.2xl` | `24` | Outer workspace canvas padding (`24,20,24,20`), dialog padding |
| `Space.3xl` | `32` | Empty-state vertical breathing room |

**Standard Thickness Tokens (`Thickness`):**
- `Padding.Page`: `24,16,24,20`
- `Padding.Card`: `16,14,16,14`
- `Padding.CardCompact`: `12,10,12,10`
- `Padding.Dialog`: `24,20,24,20`
- `Padding.Button`: `14,6,14,6`
- `Padding.ButtonSmall`: `10,4,10,4`
- `Padding.Input`: `10,6,10,6`
- `Padding.Cell`: `12,8,12,8`
- `Padding.Badge`: `8,3,8,3`

---

## 3. Window Grid & Responsive Layout System

| Breakpoint | Window Width | Sidebar Width | Inspector Panel | KPI Row Layout |
|---|---|---|---|---|
| **Minimum (Compact)** | `1280 × 720` | `200 px` (or collapsed `56 px`) | `320 px` docked right (collapsible drawer) | 4-column equal width, compact padding |
| **Standard Desktop** | `1366 × 768` | `220 px` | `340 px` docked right | 4-column equal width |
| **Full HD (Target)** | `1920 × 1080` | `240 px` | `380 px` docked right | 4-column equal width (`MaxWidth` cards capped comfortably) |
| **QHD / 4K Scaled** | `2560 × 1440`+ | `240 px` | `400 px` docked right | 4-column equal width; `DataGrid` absorbs extra horizontal width |

**Core Shell Grid (`MainWindow.xaml`):**
- Column 0: `SidebarWidth` (`220` expanded / `56` compact) — full height background `Brush.Bg.Sidebar`.
- Column 1: `*` — Main content area (`Row 0`: `52 px` Header Bar; `Row 1`: optional `InfoBar` strip `Auto`; `Row 2`: `*` Active View Content; `Row 3`: `28 px` Status Bar).
- Minimum Window Size: `MinWidth="1280" MinHeight="720"`.

---

## 4. Border Radius System

| Token Key (XAML) | Value | Usage |
|---|---|---|
| `Radius.None` | `0` | Window outer edge, full-bleed dividers |
| `Radius.xs` | `3` | Checkboxes, small progress bar track, code chips |
| `Radius.sm` | `4` | Buttons, TextBoxes, ComboBoxes, sidebar active pill accent bar (`3×16`), tooltips |
| `Radius.md` | `6` | Navigation items, nested inner panels, list selection highlights, menu popups |
| `Radius.lg` | `8` | Primary Cards, KPI Cards, DataGrid containers, Inspector panel, InfoBars, Dialogs |
| `Radius.Pill` | `12` | Status badges (`SAFE`, `CAUTION`, `PROTECTED`), Admin/Standard User pill, filter chips |

---

## 5. Elevation & Shadow System

Direction 1 relies primarily on **surface layering + `1 px` borders** (compatible with software rendering in VMs and low-power laptops). Shadows are reserved strictly for floating overlays:

| Level | WPF Effect | Usage |
|---|---|---|
| **Level 0 (Flat)** | None + `1 px` `Brush.Border.Subtle` | Cards, DataGrid containers, Inspector panel, KPI cards |
| **Level 1 (Raised Flyout)** | `DropShadowEffect BlurRadius="12" ShadowDepth="2" Opacity="0.14" Direction="270" Color="#000000"` | ComboBox dropdowns, Context menus, Tooltips |
| **Level 2 (Modal Dialog)** | `DropShadowEffect BlurRadius="24" ShadowDepth="6" Opacity="0.24" Direction="270" Color="#000000"` + `40%` scrim overlay | Confirmation dialogs, Plan Preview modal, Elevation prompt |

*Note for WPF performance:* Never apply `DropShadowEffect` inside `DataGridRow`, `ListBoxItem`, or repeatedly scrolling containers. Apply it only to popup/dialog chrome or a separate shadow `Border` behind content.

---

## 6. Iconography Source & Licensing

- **Primary Icon Font:** `Segoe Fluent Icons` (pre-installed on all Windows 11 builds, including `10.0.26300`).
- **Automatic Fallback:** `Segoe MDL2 Assets` via XAML `FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets"` so icons render cleanly even if tested on older environments.
- **License:** Built-in Windows system font glyphs — **zero third-party redistribution or license files required**.
- **Custom Vector Geometry (`PathGeometry`):** Reserved only for:
  1. WinDriver Toolkit application logo mark (chip + Windows shield motif, `24×24` & `32×32`).
  2. Status badge micro-icons if crisp dual-stroke contrast is needed (Shield Check for `SAFE`, Warning Triangle for `CAUTION`, Padlock for `PROTECTED`).

### Standard Icon Sizes
| Size | Usage |
|---|---|
| `12 px` | Inline badge icons (`SAFE`, `CAUTION`, `PROTECTED`), sort arrows, chevron micro-indicators |
| `14 px` | Toolbar buttons, table row inline status icons |
| `16 px` | Navigation sidebar items, input adorners (search/clear), InfoBar icons |
| `20 px` | Card header icons, dialog header icons, KPI card right-aligned glyphs |
| `32 px` | Empty-state / Requires-Administrator state hero icons (in a `56×56` tinted circular container) |

### Key Glyph Mapping (Segoe Fluent Icons)
| Semantic Role | Glyph Codepoint | Name |
|---|---|---|
| Dashboard | `&#xE80F;` | Home |
| USB Drivers | `&#xE88E;` / `&#xECF0;` | USB |
| Other Drivers | `&#xE964;` / `&#xE7F4;` | Devices / Hardware |
| Driver Inventory | `&#xE8FD;` | BulletedList / List |
| Backup & Restore | `&#xE81C;` | History / Restore |
| Driver Installation | `&#xE896;` | Download / Install |
| Driver Cleanup | `&#xE74D;` / `&#xEA99;` | Delete / Cleanup Broom |
| Health Check | `&#xE95E;` | Heartbeat / Health |
| Online Discovery | `&#xE774;` | Globe |
| Reports | `&#xE9F9;` | DocumentReport |
| CLI Console | `&#xE756;` | CommandPrompt |
| Settings | `&#xE713;` | Settings |
| Risk: SAFE | `&#xEA18;` | ShieldCheck / DefenderApp |
| Risk: CAUTION | `&#xE7BA;` | Warning |
| Risk: PROTECTED | `&#xE72E;` | Lock |
| Elevation / Admin | `&#xE730;` | Shield / Permissions |
| Refresh / Rescan | `&#xE72C;` | Refresh |
| Search | `&#xE721;` | Search |
| External Link | `&#xE8A7;` | OpenInNewWindow |
| Copy | `&#xE8C8;` | Copy |
| Folder Browse | `&#xE838;` | FolderOpen |
| Error | `&#xEA39;` | ErrorBadge |
| Info | `&#xE946;` | Info |
| Success | `&#xE73E;` | CheckMark |

---

## 7. WPF ResourceDictionary Architecture

```text
src/Gui/Themes/
├── LightTheme.xaml        # SolidColorBrush tokens (Direction 1 Light)
├── DarkTheme.xaml         # SolidColorBrush tokens (Direction 1 Dark)
├── Typography.xaml        # FontFamily, FontSize, TextBlock styles
├── Metrics.xaml           # Spacing, CornerRadius, GridLength, Sizing
├── Icons.xaml             # FontFamily + reusable PathGeometry resources
└── Controls.xaml          # Button, TextBox, ComboBox, DataGrid, Badge, Card, InfoBar, Dialog styles
```

**Theme Switching Strategy (PowerShell 5.1 safe):**  
Replace only `MergedDictionaries[0]` (`LightTheme.xaml` ↔ `DarkTheme.xaml`) at runtime while all styles reference keys via `{DynamicResource Brush.*}`. Never use `{StaticResource}` for theme-dependent color brushes so live theme toggling updates open views instantly without restarting the window.
