# WinDriver Toolkit — Accessibility Specification

Target standard: **WCAG 2.1 Level AA** & **Windows UI Automation (UIA)** best practices for WPF desktop applications.

---

## 1. Color & Contrast Compliance
- All normal text (`12–13 px`) maintains **≥ 4.5:1** contrast against its surface in both Light and Dark themes (verified pairs in `COLOR_TOKENS.md`).
- Large text (`≥ 18 px` bold or `≥ 22 px`), icons, and interactive control borders maintain **≥ 3.0:1**.
- **Color Independence:** Risk tiers (`SAFE`, `CAUTION`, `PROTECTED`) are always distinguished by **three redundant cues**:
  1. Distinct icon shape (Shield Check / Warning Triangle / Padlock)
  2. Explicit uppercase text label
  3. Interactive control state (locked/disabled checkbox on `PROTECTED`)
- **High Contrast Mode:** On startup and `SystemParameters.StaticPropertyChanged` (`HighContrast`), automatically swap to Windows `SystemColors.*BrushKey` resources so user accessibility themes are honored cleanly.

---

## 2. Keyboard Accessibility
- **100% Keyboard Operable:** Every screen, filter, table row, copy icon, modal checkbox, and sidebar item is reachable via `Tab`, `Shift+Tab`, `Arrow keys`, `Enter`, `Space`, and `Esc`.
- **Visible Focus Indicator:** Every focusable control uses a high-contrast `2 px` `Brush.Border.Focus` ring (`#0067C0` Light / `#60CDFF` Dark) with `1–2 px` offset. Never set `FocusVisualStyle="{x:Null}"` without providing an explicit replacement visual.
- **Logical Tab Order:** Left Sidebar → Top Header (`Restart as Admin`, `Search`) → Active Toolbar/Tabs → DataGrid → Driver Detail Inspector → Bottom Action Bar → Status Bar.
- **Safe Modal Focus Trap:** Opening any modal moves keyboard focus to the `Cancel` button (never directly to `Confirm Removal`). `Tab` cycles inside the modal until dismissed.

---

## 3. Screen Reader & UI Automation (WPF `AutomationProperties`)
Apply explicit `AutomationProperties` on every non-text or composite control:

| Control | Required Properties |
|---|---|
| Icon-only buttons (`Copy`, `Refresh`, `Expand`, `Collapse Sidebar`) | `AutomationProperties.Name` (e.g., `"Copy Hardware ID"`) + matching `ToolTip` |
| Risk Badges | `AutomationProperties.Name="Risk: Protected. Cannot be selected for removal."` |
| `PROTECTED` Disabled Checkboxes | `AutomationProperties.Name="Selection locked: Protected system driver"` + `AutomationProperties.HelpText` stating matched rule |
| KPI Cards | Combine value + label into one readable name (e.g., `"Problem Devices: 2. Activate to open Health Check."`) |
| Dynamic `InfoBar` & Progress Updates | `AutomationProperties.LiveSetting="Polite"` for status/progress; `"Assertive"` for blocking safety errors |
| Sidebar Collapse Toggle | `AutomationProperties.Name="Toggle navigation sidebar"` + accurate expanded/collapsed state |
| DataGrid Columns | Meaningful `Header` text; `AutomationProperties.Name` on template checkbox column (`"Select for action"`) |

---

## 4. DPI Scaling & Display Resolutions (100%–200%)
- **Use WPF Device-Independent Units only** — never hard-code pixel-bitmap icons or fixed `Height` values on text containers that wrap at 150%–200% scaling.
- Use `MinHeight` on cards, `InfoBar`, and table headers so wrapped text expands cleanly without clipping.
- Test matrix before release:
  - `1280 × 720` @ `100%` (minimum window floor)
  - `1366 × 768` @ `100%` (common laptop baseline)
  - `1920 × 1080` @ `100%` & `125%` & `150%` (primary Windows 11 target)
  - `2560 × 1440` @ `125%` & `150%`
  - `3840 × 2160` @ `175%` & `200%`
- Enable `UseLayoutRounding="True"` and `SnapsToDevicePixels="True"` on `MainWindow` to keep `1 px` borders razor-sharp at fractional scaling (`125%`, `150%`, `175%`).
- Do **not** rely on hover-only tooltips for safety-critical warnings; critical reasons also appear as visible text inside the Inspector and Plan Preview modal.
