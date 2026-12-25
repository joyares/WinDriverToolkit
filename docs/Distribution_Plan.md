# Distribution Plan: how people install and use WinDriver Toolkit

## How it works today (version 1.0.0 beta zip)

1. Download `WinDriverToolkit-1.0.0.zip` and unzip it.
2. Double-click `Setup.cmd` and approve the administrator request (or `Start.cmd` to run without installing).
3. Open **WinDriver Toolkit** from the Start menu.

## Release stages

| Stage | For whom | What ships | Ready when |
|---|---|---|---|
| 0. Private test | You | Current zip | VM_Test_Checklist.md passes |
| 1. Beta | A few technical people | Zip with `Setup.cmd` and `Start.cmd` (double-click) | No data loss or wrong removal reported; tested on a retail Windows 11 |
| 2. Public | Everyone | `WinDriverToolkit-Setup.exe` (Inno Setup) plus the zip | Beta feedback fixed |
| 3. Wider reach | Everyone | Code signing, then `winget` | Public release is stable |

**Where to publish:** GitHub Releases, with the SHA-256 beside each download. It is free and keeps old versions.

## Work before stage 1

- [ ] Run the VM checklist.
- [x] Ship only user documents in the zip.
- [x] Add `Setup.cmd` (asks for administrator, runs `Install.ps1`) and `Start.cmd` (runs without installing).
- [x] Choose a licence and add `LICENSE` (MIT).
- [ ] Write a short user guide with screenshots (English and Bengali).

## Work before stage 2

- [ ] Inno Setup installer: Program Files, Start menu shortcut, entry in "Installed apps" with uninstall.
- [ ] A version check the user starts by hand, or just a link to the Releases page. The app sends nothing over the network today.
- [ ] A place to report problems (GitHub Issues), asking for the log folder.

## Things users will meet

| Situation | What happens | Plan |
|---|---|---|
| Unsigned download | Windows SmartScreen may warn about the installer | Say so on the download page, publish the hash; buy code signing when there are users (check price and availability first) |
| Company PC with a script policy | PowerShell scripts may be blocked even with `Bypass` | State that managed PCs need IT approval |
| Standard user | Can look, report and back up selected drivers | Changes need "Restart as Administrator" |
| Windows 10 | Not supported or tested | State "Windows 11" clearly |

## What a user does with it

| Goal | Steps |
|---|---|
| Find problems | Health Check → select a finding → Search Official Source |
| Save drivers before reinstalling Windows | Backup & Restore → create a backup → copy the folder to another disk |
| Put drivers back | Backup & Restore → History → choose the backup → Restore → check the preview → confirm |
| Fix a phone that is not detected | USB Drivers → see the mode → Online Sources → download → Install |
| Remove old drivers | Cleanup → filter SAFE → Dry Run Preview → Build Cleanup Plan → confirm |

Rule to tell every user: **if unsure, do not remove it.** Cleanup frees little space; a missing driver costs far more.
