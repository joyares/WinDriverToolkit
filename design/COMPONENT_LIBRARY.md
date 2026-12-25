# WinDriver Toolkit — Component Library

Every component below is designed for native **WPF / XAML on PowerShell 5.1 (.NET Framework 4.8.1)**. Reuse these styles from `src/Gui/Themes/Controls.xaml` across all 12 screens—never inline one-off colors or margins inside view XAML.

---

## 1. Buttons

| Style Key | Height | CornerRadius | Appearance | States |
|---|---|---|---|---|
| `Btn.Primary` | `32 px` | `4 px` | Fill `Brush.Accent.Primary`, Text `Brush.Text.OnAccent`, no border | Hover: `Accent.Hover`; Pressed: `Accent.Pressed`; Disabled: `Opacity 0.45`; Focus: `2 px` `Border.Focus` |
| `Btn.Secondary` | `32 px` | `4 px` | Fill `Brush.Bg.Surface`, Border `1 px` `Brush.Border.Strong`, Text `Brush.Text.Primary` | Hover: `Bg.SurfaceHover`; Pressed: `Bg.SurfacePressed`; Disabled: `Text.Disabled` |
| `Btn.Danger` | `32 px` | `4 px` | Fill `Brush.Risk.Protected.Fg` (`#A4262C` light / `#FF99A4` dark), Text inverse | Hover: darken 10%; Disabled: `Opacity 0.45`. Reserved strictly for final destructive confirm inside modal dialogs |
| `Btn.Subtle` | `32 px` | `4 px` | Transparent fill, no border, Text `Brush.Text.Primary` | Hover: `Bg.SurfaceHover`; Pressed: `Bg.SurfacePressed` (used for toolbar/inspector icon actions) |
| `Btn.Hyperlink` | `Auto` | `4 px` | Transparent fill, Text `Brush.Text.Link`, underline on hover | Used for `Search Driver Online`, `View Log`, `Open Folder` |
| `Btn.Icon` | `28×28 px` | `4 px` | Transparent, centered `14 px` glyph | Hover: `Bg.SurfaceHover`; requires `ToolTip` & `AutomationProperties.Name` |

**Button Content Rules:**
- Pair optional `14 px` leading glyph + `6 px` gap + concise verb-noun label (`Export Backup`, `Restart as Admin`, `Build Cleanup Plan`).
- Never place two `Btn.Primary` buttons side by side in the same group; one primary action per panel/modal.

---

## 2. Inputs & Filter Controls

### TextBox (`Input.Text` / `Input.Search`)
- Height: `32 px`, CornerRadius: `4 px`, Padding: `10,0,10,0`, Border: `1 px` `Brush.Border.Strong`, Background: `Brush.Bg.Surface`.
- Focus: bottom `2 px` accent border (`Brush.Accent.Primary`) + subtle outer focus ring.
- Search variant adds leading `Search` glyph (`&#xE721;`), placeholder (`"Search name, oem#.inf, provider, HWID..."`), and trailing clear `×` button when text is non-empty.

### ComboBox (`Input.Select`)
- Height: `32 px`, CornerRadius: `4 px`, consistent border/focus styling.
- Popup menu uses Level 1 shadow, `6 px` radius, `4 px` item margin, `32 px` item height.

### CheckBox (`Input.Check`)
- `18×18 px`, `3 px` radius.
- **Safety Locked Variant (`Input.Check.Protected`):** Bound to `!IsProtected`. When `IsProtected == true`: unchecked, `IsEnabled="False"`, subtle lock glyph replaces or overlays checkbox with tooltip `"Protected driver — cannot be selected for removal"`.

---

## 3. Cards

### Standard Surface Card (`Card.Default`)
- Background: `Brush.Bg.Surface`
- Border: `1 px` `Brush.Border.Subtle`
- CornerRadius: `8 px`
- Padding: `16,14,16,14`
- Elevation: Flat (Level 0)

### KPI Metric Card (`Card.Kpi`)
- Height: `84 px` (`MinWidth="180"`), `8 px` radius, `1 px` border.
- Layout: `Grid` with 2 columns:
  - Left: `Type.KpiValue` (number, tabular numerals) above `Type.Caption` (label, `Brush.Text.Secondary`).
  - Right (top-aligned): `20 px` semantic glyph (e.g., accent blue package, red error badge, amber broom).
- Clickable variant acts as a quick filter/jump (e.g., clicking `Problem Devices (2)` navigates to Health Check filtered to problems). Hover subtly shifts border to `Brush.Accent.Primary`.

---

## 4. Tables (`DataGrid`)

All inventory tables (`USB Drivers`, `Other Drivers`, `Inventory`, `Cleanup`, `Install Scan`, `Backup History`, `Health Findings`) share `Grid.Standard`:
- Wrapped in a `Border` with `8 px` corner radius, `1 px` `Brush.Border.Subtle`, `Brush.Bg.Surface`.
- **Virtualization mandatory:** `EnableRowVirtualization="True" EnableColumnVirtualization="True" VirtualizingPanel.IsVirtualizing="True" VirtualizingPanel.VirtualizationMode="Recycling"` (keeps 390+ device rows instantaneous).
- **Row Height:** `38 px` (comfortable Fluent density). Header Height: `34 px` (`Type.TableHeader`, `Brush.Bg.SurfaceAlt`, bottom `1 px` border).
- **Selection:** `SelectionMode="Extended"` for multi-select; selected row uses `Brush.Bg.Selected` with a `3 px` left accent bar (`Brush.Accent.Primary`).
- **Sorting:** Clicking any column header sorts ascending/descending with `10 px` sort chevron indicator; `Risk` sorts by severity (`SAFE` → `CAUTION` → `PROTECTED` or reverse).
- **Horizontal Scrolling:** Enabled automatically when window is at `1280×720` with Inspector open; core columns (`Checkbox`, `Name / INF`, `Class`, `Risk`) remain anchored on the left (`FrozenColumnCount`).

---

## 5. Status Badges & Pills

Consistent `Border` style (`Badge.Base`): `CornerRadius="12"`, `Padding="8,3,8,3"`, `HorizontalAlignment="Left"`, horizontal `StackPanel` with `12 px` icon + `4 px` gap + `Type.Badge` uppercase text.

| Badge Style | Icon | Label Examples | Colors |
|---|---|---|---|
| `Badge.Safe` | ShieldCheck (`&#xEA18;`) | `SAFE`, `VERIFIED`, `SIGNED`, `OK` | `Brush.Risk.Safe.*` |
| `Badge.Caution` | Warning (`&#xE7BA;`) | `CAUTION`, `SELF-SIGNED`, `STANDARD USER`, `SUPERSEDED` | `Brush.Risk.Caution.*` |
| `Badge.Protected` | Lock (`&#xE72E;`) | `PROTECTED`, `UNSIGNED`, `ERROR`, `INCOMPLETE` | `Brush.Risk.Protected.*` |
| `Badge.Info` | Info (`&#xE946;`) | `ADMIN`, `ACTIVE`, `HIGH CONF.` | `Brush.Info.*` |
| `Badge.Neutral` | Dot / Dash | `DISCONNECTED`, `DISABLED (22)`, `UNAVAILABLE` | `Brush.Neutral.*` |

*Accessibility rule:* Every badge includes `AutomationProperties.Name` describing both tier and meaning (e.g., `"Risk level: Protected. Cannot be selected for removal."`).

---

## 6. Navigation Components

### Sidebar Item (`Nav.Item`)
- Height: `36 px`, CornerRadius: `6 px`, Margin: `8,2,8,2`, Padding: `10,0,10,0`.
- Icon (`16 px`) + `12 px` gap + `Type.Body` label.
- **Active State:** Background `Brush.Accent.Subtle` / `Brush.Bg.Selected`, left-edge `3×16 px` rounded vertical pill (`Brush.Accent.Primary`), text `SemiBold`.
- **Collapsed State (`56 px` rail):** Label hidden, icon centered, `ToolTip` displays full label.

### Top Segmented Tabs (`Tab.Inline`)
- Used above tables (`All Drivers | Third-Party | Inbox | Problematic`).
- Height: `32 px`, text `Type.BodyStrong` when active with `2 px` bottom `Brush.Accent.Primary` bar; inactive uses `Brush.Text.Secondary`.

---

## 7. Notifications & Inline Banners (`InfoBar`)

Horizontal `Border` (`CornerRadius="8"`, `Padding="14,10,14,10"`, `1 px` semantic border):
- Leading `16 px` icon + Bold title + concise message + optional right-aligned action button (`Restart as Admin`, `Rebuild Plan`, `Open Folder`) + optional dismiss `×`.
- **Variants:** `InfoBar.Info`, `InfoBar.Success`, `InfoBar.Warning`, `InfoBar.Error`, `InfoBar.AdminRequired`.
- **Toast Notifications:** Non-blocking top-right / bottom-right transient pill (`4 s` auto-dismiss, never used for errors or destructive warnings—those stay persistent inside `InfoBar` or modal dialogs).

---

## 8. Modal Dialogs

- Hosted inside an overlay `Grid` spanning the entire `MainWindow` with `Brush.Bg.Overlay` scrim (`IsHitTestVisible="True"` to block background clicks).
- Card: `CornerRadius="8"`, `BorderThickness="1"`, Level 2 `DropShadowEffect`, `Padding="24,20,24,20"`, `MinWidth="440"`, `MaxWidth="640"`.
- **Structure:** Header (`20 px` icon + `Type.SectionTitle`) → Body (scrollable if > `400 px` height) → Action Footer (right-aligned: `Cancel` secondary on left, primary/danger confirm on right).
- **Mandatory Safety Confirmation Elements:**
  1. Target count + list of exact `oem#.inf` and original INF names (`Font.Mono`).
  2. Plan ID hash (`Plan ID: a9f3c2...`).
  3. Exact `pnputil` command preview (`Font.Console`).
  4. Recovery note (`"Verified export will be created before removal"`).
  5. Per-package acknowledgement checkbox whenever any `CAUTION` package is included (`Confirm` button remains disabled until all are checked).

---

## 9. Driver Detail Inspector Panel

- Docked right panel (`320–400 px` wide, resizable via `GridSplitter`), `CornerRadius="8"`, `1 px` `Brush.Border.Subtle`, `Brush.Bg.Surface`.
- Vertical layout:
  1. Header: Icon + Device/Package Name + `(oem42.inf)` + Risk Badge + Close/Collapse button.
  2. Scrollable Key-Value sections (`Type.Caption` label above selectable `Type.Mono` or `Type.Body` value with inline Copy icon).
  3. Sticky Footer: Primary action (`Export Backup`), Secondary action (`View Cleanup Plan` or `Restore`), and subtle link (`Search Driver Online`).
