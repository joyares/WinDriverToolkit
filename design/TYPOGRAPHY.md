# WinDriver Toolkit — Typography System

**UI Font Family:** `Segoe UI Variable Text, Segoe UI, sans-serif`  
**Display Font Family:** `Segoe UI Variable Display, Segoe UI, sans-serif`  
**Monospace Technical Font:** `Cascadia Code, Cascadia Mono, Consolas, Courier New`  
**Icon Font:** `Segoe Fluent Icons, Segoe MDL2 Assets`

All fonts are built into Windows 11 (zero external font files required).

---

## 1. XAML FontFamily Resource Keys

```xml
<FontFamily x:Key="Font.UI">Segoe UI Variable Text, Segoe UI</FontFamily>
<FontFamily x:Key="Font.Display">Segoe UI Variable Display, Segoe UI</FontFamily>
<FontFamily x:Key="Font.Mono">Cascadia Code, Cascadia Mono, Consolas</FontFamily>
<FontFamily x:Key="Font.Icon">Segoe Fluent Icons, Segoe MDL2 Assets</FontFamily>
```

---

## 2. Type Scale & Usage Rules

| Style Key (XAML) | Family | Size (px) | Weight | LineHeight | Usage |
|---|---|---|---|---|---|
| `Type.PageTitle` | `Font.Display` | `22` | `SemiBold` | `28` | Screen header title (`Driver Inventory`, `Backup & Restore`) |
| `Type.SectionTitle` | `Font.Display` | `16` | `SemiBold` | `22` | Card section headings, dialog titles, Inspector title |
| `Type.KpiValue` | `Font.Display` | `26` | `SemiBold` | `30` | Dashboard KPI numbers (`170`, `390`, `2`, `105`) |
| `Type.Subtitle` | `Font.UI` | `13` | `Normal` | `18` | Secondary page descriptions, sub-headers |
| `Type.Body` | `Font.UI` | `13` | `Normal` | `18` | Default body text, form labels, dialog copy |
| `Type.BodyStrong` | `Font.UI` | `13` | `SemiBold` | `18` | Emphasized row titles, active nav item, key labels |
| `Type.TableHeader` | `Font.UI` | `12` | `SemiBold` | `16` | `DataGridColumnHeader` text |
| `Type.TableCell` | `Font.UI` | `12.5` | `Normal` | `17` | Standard table cell values (Name, Provider, Status) |
| `Type.Caption` | `Font.UI` | `11.5` | `Normal` | `15` | Helper text, status bar segments, timestamps, KPI labels |
| `Type.Badge` | `Font.UI` | `10.5` | `SemiBold` | `12` | Uppercase pills (`SAFE`, `CAUTION`, `PROTECTED`, `ADMIN`) |
| `Type.Mono` | `Font.Mono` | `12` | `Normal` | `17` | `oem42.inf`, `android_winusb.inf`, versions (`11.0.0.0`), HWIDs, Instance IDs |
| `Type.MonoSmall` | `Font.Mono` | `11` | `Normal` | `15` | SHA-256 hashes, GUIDs, multi-line HWID chip lists |
| `Type.Console` | `Font.Mono` | `12` | `Normal` | `18` | CLI Console output, exact `pnputil` command previews |

---

## 3. Technical Readability Rules

1. **Always use `Font.Mono` for:**
   - Published INF names (`oem42.inf`, `oem18.inf`)
   - Original INF names (`android_winusb.inf`, `netwtw10.inf`, `winusb_libwdi.inf`)
   - Driver versions (`23.40.0.4`, `6.1.7600.16385`)
   - Hardware IDs & Compatible IDs (`USB\VID_18D1&PID_4EE2&MI_01`, `USB\Class_FF&SubClass_42&Prot_01`)
   - Instance IDs, Class GUIDs, SHA-256 hashes, Plan IDs, file paths, and `pnputil` command previews
2. **Tabular alignment:** Apply `Typography.NumeralAlignment="Tabular"` on KPI values, versions, dates, package counts, and file sizes so columns align vertically.
3. **Truncation & Tooltips:** Long driver names, signer names, and hardware IDs use `TextTrimming="CharacterEllipsis"` inside DataGrid cells, always paired with a `ToolTip` displaying the full untruncated string.
4. **Selectable Technical Text:** Inside the Driver Detail Inspector, CLI Console, and Plan Preview dialogs, wrap technical strings (INF names, HWIDs, Instance IDs, SHA-256 hashes, paths) in read-only `TextBox` controls (`IsReadOnly="True" BorderThickness="0" Background="Transparent"`) or provide an inline **Copy** icon button so technicians can copy values with zero friction.
5. **Minimum Font Size:** Never use text smaller than `10.5 px` (reserved strictly for uppercase pill badges). Body and table text stay at `12–13 px` for comfortable readability across 100%–200% DPI scaling.
6. **Casing:** Use **Title Case** for navigation items, buttons, and screen titles (`Backup & Restore`, `Export Backup`). Use **Sentence case** for descriptions, empty states, warnings, and dialog copy. Use **UPPERCASE** only for short risk/elevation pills (`SAFE`, `CAUTION`, `PROTECTED`, `UNELEVATED`).
