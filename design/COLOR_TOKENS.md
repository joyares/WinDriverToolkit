# WinDriver Toolkit — Color Tokens (Light & Dark Themes)

All colors are defined as WPF `SolidColorBrush` keys using `#AARRGGBB` / `#RRGGBB` hex values.  
**Rule:** Always consume via `{DynamicResource <Key>}` so runtime Light ↔ Dark switching works cleanly without restarting the application.

---

## 1. Surface & Background Tokens

| XAML Brush Key | Light Theme | Dark Theme | Usage |
|---|---|---|---|
| `Brush.Bg.App` | `#F9F9F9` | `#202020` | Main window content canvas |
| `Brush.Bg.Sidebar` | `#F3F3F3` | `#1C1C1C` | Left navigation rail & top header chrome |
| `Brush.Bg.Surface` | `#FFFFFF` | `#2B2B2B` | Cards, DataGrid background, Inspector panel, Inputs |
| `Brush.Bg.SurfaceAlt` | `#F5F6F7` | `#252525` | Alternating subtle DataGrid rows, table header, code blocks |
| `Brush.Bg.SurfaceHover` | `#EFEFEF` | `#353535` | Hovered list/nav item, hovered table row |
| `Brush.Bg.SurfacePressed` | `#E5E5E5` | `#2F2F2F` | Pressed button / nav item |
| `Brush.Bg.Selected` | `#EBF3FC` | `#1E3A54` | Selected DataGrid row, active nav highlight tint |
| `Brush.Bg.SelectedHover` | `#DDEBF9` | `#244666` | Hovered selected row |
| `Brush.Bg.Overlay` | `#66000000` | `#99000000` | Modal dialog scrim backdrop |
| `Brush.Bg.Console` | `#1E1E1E` | `#141414` | CLI Console output surface (always dark for log readability) |

---

## 2. Border & Divider Tokens

| XAML Brush Key | Light Theme | Dark Theme | Usage |
|---|---|---|---|
| `Brush.Border.Subtle` | `#E5E5E5` | `#383838` | Card borders, Inspector divider, section lines |
| `Brush.Border.Strong` | `#CCCCCC` | `#4D4D4D` | Input borders, outlined buttons, table gridlines |
| `Brush.Border.Focus` | `#0067C0` | `#60CDFF` | Keyboard focus ring (`2 px` outline) |
| `Brush.Border.Selected` | `#0067C0` | `#60CDFF` | Active sidebar indicator pill (`3 px`), active tab underline |
| `Brush.Border.Disabled` | `#EBEBEB` | `#303030` | Disabled button/checkbox/input outline |

---

## 3. Text & Icon Tokens

| XAML Brush Key | Light Theme | Dark Theme | Contrast (vs Surface) | Usage |
|---|---|---|---|---|
| `Brush.Text.Primary` | `#1A1A1A` | `#FFFFFF` | 17.1:1 / 14.3:1 | Headings, cell values, primary labels |
| `Brush.Text.Secondary` | `#5C5C5C` | `#C8C8C8` | 6.6:1 / 8.8:1 | Metadata labels, table headers, subtitles |
| `Brush.Text.Tertiary` | `#767676` | `#9E9E9E` | 4.5:1 / 5.4:1 | Placeholders, timestamps, `Unavailable` hints |
| `Brush.Text.Disabled` | `#A0A0A0` | `#6E6E6E` | — | Disabled buttons, locked `PROTECTED` row text tint |
| `Brush.Text.OnAccent` | `#FFFFFF` | `#000000` | 5.6:1 / 11.8:1 | Text/icon on `Brush.Accent.Primary` |
| `Brush.Text.Link` | `#005A9E` | `#60CDFF` | 7.0:1 / 8.5:1 | Official vendor links, inline actions |
| `Brush.Text.Console` | `#E4E4E4` | `#E4E4E4` | 13.6:1 | CLI output text on `Brush.Bg.Console` |

---

## 4. Brand Accent Tokens (Windows 11 Fluent Blue)

| XAML Brush Key | Light Theme | Dark Theme | Usage |
|---|---|---|---|
| `Brush.Accent.Primary` | `#0067C0` | `#4CC2FF` | Primary buttons, active tab underline, nav pill, focus |
| `Brush.Accent.Hover` | `#005A9E` | `#60CDFF` | Primary button hover |
| `Brush.Accent.Pressed` | `#004C87` | `#39B5F5` | Primary button pressed |
| `Brush.Accent.Subtle` | `#EBF3FC` | `#1B374D` | Active nav item background, info pill background |
| `Brush.Accent.Text` | `#004E8C` | `#7AD4FF` | Text inside accent-tinted badges/links |

---

## 5. Semantic & Status Tokens

Every semantic role defines **Background**, **Border**, and **Foreground** so badges and `InfoBar` banners maintain strong legibility in both themes.

### Risk: SAFE (Third-party, verified unlinked, still requires preview + export)
| Key | Light Theme | Dark Theme |
|---|---|---|
| `Brush.Risk.Safe.Bg` | `#DFF6DD` | `#163318` |
| `Brush.Risk.Safe.Border` | `#A7E0A3` | `#2D6630` |
| `Brush.Risk.Safe.Fg` | `#0F5C13` | `#6CCB5F` |

### Risk: CAUTION (Associated devices / extension driver — extra ack required)
| Key | Light Theme | Dark Theme |
|---|---|---|
| `Brush.Risk.Caution.Bg` | `#FFF4CE` | `#3B2E0D` |
| `Brush.Risk.Caution.Border` | `#F0D57A` | `#7A5C12` |
| `Brush.Risk.Caution.Fg` | `#7A4F01` | `#FCE100` |

### Risk: PROTECTED (Inbox / boot / storage / system / host controller — unselectable)
| Key | Light Theme | Dark Theme |
|---|---|---|
| `Brush.Risk.Protected.Bg` | `#FDE7E9` | `#3F171A` |
| `Brush.Risk.Protected.Border` | `#F1A8AE` | `#7D2B32` |
| `Brush.Risk.Protected.Fg` | `#A4262C` | `#FF99A4` |

### Operational States (Info, Success, Warning, Danger, Admin Elevation)
| Role | Light Bg | Light Border | Light Fg | Dark Bg | Dark Border | Dark Fg |
|---|---|---|---|---|---|---|
| **Info** | `#EBF3FC` | `#B7D5F2` | `#004E8C` | `#1B374D` | `#2B5B80` | `#7AD4FF` |
| **Success** | `#DFF6DD` | `#A7E0A3` | `#0F5C13` | `#163318` | `#2D6630` | `#6CCB5F` |
| **Warning / Standard User** | `#FFF4CE` | `#F0D57A` | `#7A4F01` | `#3B2E0D` | `#7A5C12` | `#FCE100` |
| **Error / Problem Device** | `#FDE7E9` | `#F1A8AE` | `#A4262C` | `#3F171A` | `#7D2B32` | `#FF99A4` |
| **Elevated (Admin)** | `#E6F0FA` | `#9EC5E8` | `#004578` | `#1A3550` | `#346B99` | `#80CFFF` |
| **Neutral / Disabled (Code 22)** | `#F0F0F0` | `#D4D4D4` | `#505050` | `#333333` | `#4D4D4D` | `#BDBDBD` |

---

## 6. Contrast & Non-Color Safety Rules

1. All primary and secondary body text meets or exceeds **WCAG 2.1 AA (4.5:1)**.
2. All interactive borders and focus rings meet **>= 3:1** against adjacent surfaces.
3. On Dark theme, `Brush.Accent.Primary` shifts to bright sky-blue (`#4CC2FF`) with **black** text (`Brush.Text.OnAccent = #000000`) to preserve high readability without glowing halation.
4. Risk pills **never** rely on color alone:
   - `SAFE`: Shield-check glyph + `"SAFE"` uppercase text
   - `CAUTION`: Warning triangle glyph + `"CAUTION"` uppercase text
   - `PROTECTED`: Padlock glyph + `"PROTECTED"` uppercase text + disabled checkbox in removal tables
5. Windows High Contrast Mode: When `SystemParameters.HighContrast` is true, override custom theme dictionaries with native `SystemColors.*BrushKey` bindings.
