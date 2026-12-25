# WinDriver Toolkit — Developer Handoff Guide (Claude Code)

**Approved Design Direction:** Direction 1 — Modern Windows 11 Fluent-Inspired  
**Target Stack:** Windows PowerShell 5.1, .NET Framework 4.8.1, WPF / XAML  
**Architecture Rule:** Zero third-party UI frameworks, zero WinUI 3 runtime dependencies, zero driver logic inside XAML/ViewModels. All mutations go through the `WDT` module's `New-*Plan` / `Invoke-*Plan` pipeline.

---

## 1. Design Document Index (`design/`)

| File | Purpose |
|---|---|
| `DESIGN_BRIEF.md` | Goals, personas, journeys, functional scope, UX principles, safety rules |
| `DESIGN_SYSTEM.md` | Spacing, responsive grid, radii, elevation, Segoe Fluent Icons map, dictionary structure |
| `COLOR_TOKENS.md` | Exact Light & Dark hex tokens for `LightTheme.xaml` and `DarkTheme.xaml` |
| `TYPOGRAPHY.md` | Font families, type scale, tabular numerals, monospace rules |
| `COMPONENT_LIBRARY.md` | Reusable WPF styles (`Btn.*`, `Input.*`, `Card.*`, `Grid.Standard`, `Badge.*`, `InfoBar.*`, modals) |
| `NAVIGATION.md` | Persistent shell layout, 12 sidebar items, keyboard shortcuts, cross-screen links |
| `SCREEN_SPECIFICATIONS.md` | Detailed layout & fields for all 12 screens |
| `INTERACTION_SPECIFICATIONS.md` | Workflows, dry runs, `CAUTION` acks, cancellation, error recovery, keyboard map |
| `UI_STATES.md` | Loading, empty, error, success, warning, confirmation, and requires-admin states |
| `ACCESSIBILITY.md` | WCAG AA contrast, UI Automation properties, High Contrast fallback, DPI scaling matrix |
| `DESIGN_HANDOFF.md` | This implementation blueprint |

---

## 2. Proposed `src/Gui/` File Structure

```text
src/Gui/
├── App.ps1                          # WPF bootstrap, STA check, single-instance / theme init
├── MainWindow.xaml                  # Shell grid: Sidebar | Header | InfoBar | ContentHost | StatusBar | ModalOverlay
├── Themes/
│   ├── LightTheme.xaml              # MergedDictionaries[0] (swappable at runtime)
│   ├── DarkTheme.xaml               # MergedDictionaries[0] alternative
│   ├── Typography.xaml              # FontFamily + Type.* TextBlock styles
│   ├── Metrics.xaml                 # Space.*, Padding.*, Radius.*
│   ├── Icons.xaml                   # Font.Icon + custom PathGeometry logo & badge icons
│   └── Controls.xaml                # Reusable Button, Input, Card, DataGrid, Badge, Nav, InfoBar, Dialog styles
├── Views/
│   ├── DashboardView.xaml
│   ├── UsbDriversView.xaml
│   ├── OtherDriversView.xaml
│   ├── DriverDetailsPanel.xaml      # Reusable docked right inspector + expandable mode
│   ├── BackupRestoreView.xaml
│   ├── InstallView.xaml
│   ├── CleanupView.xaml
│   ├── HealthCheckView.xaml
│   ├── OnlineDiscoveryView.xaml
│   ├── ReportsView.xaml
│   ├── CliConsoleView.xaml
│   ├── SettingsView.xaml
│   └── Dialogs/
│       ├── PlanPreviewDialog.xaml   # Shared confirmation modal (Install, Restore, Cleanup)
│       ├── ProgressDialog.xaml      # Shared sequential execution progress modal
│       └── ElevationDialog.xaml     # Restart as Administrator prompt
└── ViewModels/                      # Thin state/binding adapters over WDT engine calls
```

---

## 3. PowerShell 5.1 / WPF Implementation Constraints

1. **Use `{DynamicResource}` for every color brush:** Required for live Light ↔ Dark switching by replacing `MergedDictionaries[0]`.
2. **Load XAML safely via `[System.Windows.Markup.XamlReader]::Load`:** Always load `.xaml` only from the verified install directory (never user-writable temp paths or untrusted input — see `docs/Security.md`).
3. **Avoid `x:Class` and code-behind attributes:** PowerShell `XamlReader` rejects `x:Class`, `Click="..."`, and compiled event attributes. Bind controls programmatically in PowerShell using `$window.FindName("ControlName")` + `.Add_Click({...})`.
4. **Background Runspace Pool (STA-safe UI):** Never invoke `pnputil`, `dism`, or `Get-CimInstance` directly on the WPF UI thread. Push structured progress objects into a `[System.Collections.Concurrent.ConcurrentQueue[object]]` drained by a `DispatcherTimer` (`100 ms` tick).
5. **DataGrid Virtualization:** Mandatory on all inventory tables (`EnableRowVirtualization="True"`, `VirtualizingMode="Recycling"`, `CanUserAddRows="False"`, `IsReadOnly="True"` except template checkboxes).
6. **Rendering Quality:** Set `UseLayoutRounding="True"`, `SnapsToDevicePixels="True"`, and `TextOptions.TextFormattingMode="Display"` on `MainWindow`.
7. **Font Fallbacks:** Use `Segoe UI Variable Text, Segoe UI`, `Cascadia Code, Cascadia Mono, Consolas`, and `Segoe Fluent Icons, Segoe MDL2 Assets`.
8. **Elevation Guard:** Check `[bool]([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)` at launch; never bypass engine-level privilege checks.
9. **Path & Injection Safety:** Never interpolate device names or INF paths into shell strings or `Invoke-Expression`. Pass argument arrays; validate published names against `^oem\d+\.inf$`.

---

## 4. Recommended Implementation Order (Once Development Begins)

1. Build `Themes/` dictionaries (`LightTheme`, `DarkTheme`, `Typography`, `Metrics`, `Icons`, `Controls`) and verify with a standalone theme gallery smoke test.
2. Build `MainWindow.xaml` shell (Sidebar + Header + Elevation pill + Status Bar + Modal Overlay + Theme Switcher).
3. Wire `DriverDetailsPanel.xaml` as a reusable component first, then implement read-only screens (`Dashboard`, `UsbDrivers`, `OtherDrivers`, `HealthCheck`, `OnlineDiscovery`).
4. Implement shared `PlanPreviewDialog.xaml` and `ProgressDialog.xaml` connected to the runspace pool & named mutex.
5. Implement mutating screens (`BackupRestore`, `Install`, `Cleanup`) enforcing `PROTECTED` lockouts, `CAUTION` checkboxes, stale-plan abort (`exit 9`), and verified recovery exports.
6. Finish `Reports`, `CliConsole`, and `Settings`.

---

## 5. Design QA Acceptance Checklist

- [ ] Both Light and Dark themes swap cleanly at runtime with zero unreadable text or hard-coded hex colors inside `Views/`.
- [ ] Minimum `1280×720` layout shows zero clipped buttons or overlapping labels across `100%`, `125%`, `150%`, and `200%` DPI.
- [ ] `SAFE`, `CAUTION`, and `PROTECTED` badges are unmistakably distinguishable in grayscale.
- [ ] `PROTECTED` rows cannot be checked via mouse, `Space`, or `Ctrl+A`.
- [ ] `CAUTION` rows inside `PlanPreviewDialog` keep `Confirm` disabled until every per-package checkbox is checked.
- [ ] Missing metadata explicitly renders `Unavailable` (never blank or guessed).
- [ ] Every icon-only button has both `ToolTip` and `AutomationProperties.Name`.
- [ ] No application source files (`*.ps1`, `*.xaml`) were modified during the design phase.
