# VM Test Checklist

Covers what the automated tests cannot: everything elevated and every real driver change. Run it only in a disposable Windows 11 virtual machine. Tick each line and write down the real exit code where it differs.

## 0. Prepare

- [ ] Retail Windows 11 VM, fully booted. Take a **snapshot**.
- [ ] Copy `dist\WinDriverToolkit-1.0.0.zip` and its `.sha256` into the VM; `Get-FileHash` must match. Unzip.
- [ ] Download the **Google USB Driver** from <https://developer.android.com/studio/run/win-usb> and unzip it to `C:\usb_driver`. It is signed and installs without a phone.

## 1. Install (elevated PowerShell, in the unzipped folder)

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\install\Install.ps1
```

- [ ] Files are in `C:\Program Files\WinDriverToolkit`; the Start menu shortcut opens the window.

In the same PowerShell, define a shortcut that prints the exit code:

```powershell
function wdt { powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$env:ProgramFiles\WinDriverToolkit\wdt.ps1" @args; "exit $LASTEXITCODE" }
```

## 2. Read-only, standard user (a second, normal PowerShell; define `wdt` again)

- [ ] `wdt inventory`, `wdt health`, `wdt usb` exit 0 and match Device Manager.
- [ ] `wdt install -Path C:\usb_driver` prints a preview and plan ID, exit 0.
- [ ] The same with `-PlanId <id>` exits **3**.

## 3. Install a driver (elevated from here on)

- [ ] `wdt install -Path C:\usb_driver`: the command shown is `pnputil /add-driver ...android_winusb.inf`, marked SAFE, with no "program folder" warning.
- [ ] Add `-PlanId <id>`: exit 0 (or 3010; note it).
- [ ] `wdt inventory -Packages` shows a new `oemN.inf` for `android_winusb.inf`, risk **CAUTION** (only copy).
- [ ] Preview the same install again and run it with `-PlanId <id> -Json`. Expect exit 0 and the outcome "Already present" (pnputil 259); note what really happens.

## 4. Backup and integrity

- [ ] `wdt backup create -Package oemN.inf` exits 0; note the ID.
- [ ] `wdt backup verify -Id <id>` exits 0.
- [ ] `wdt backup create -All` exits 0 (this path uses DISM).
- [ ] `icacls C:\ProgramData\WinDriverToolkit` shows no write right for Users.
- [ ] In a normal PowerShell, creating a file in that folder is denied.
- [ ] Copy the first backup folder somewhere, add one byte to a file inside the original, verify: exit **8**. Put the copy back and verify again: exit 0.

## 5. Cleanup

- [ ] `wdt cleanup -Package oemN.inf` previews `pnputil /delete-driver oemN.inf` and changes nothing.
- [ ] `wdt cleanup -Package oemN.inf -Execute -PlanId <id>` exits **6** (CAUTION not acknowledged).
- [ ] Add `-Acknowledge oemN.inf`: exit 0, the message names a recovery backup, and the package is gone from `wdt inventory -Packages`.
- [ ] If `wdt inventory -Packages` lists a PROTECTED package, `wdt cleanup -Package <it>` exits **5**.

## 6. Restore

- [ ] `wdt restore -Id <id>` previews one `/add-driver`.
- [ ] Add `-PlanId <plan>`: exit 0 and the package is back (its `oem` number may differ).

## 7. Stale plan

- [ ] Copy `C:\usb_driver` to `C:\usb_stale`. Preview `wdt install -Path C:\usb_stale`.
- [ ] Add a comment line to the INF in `C:\usb_stale`, then run with the old `-PlanId`: exit **9**, nothing installed.

## 8. Window

- [ ] Start as a normal user; "Restart as Administrator" asks through UAC and comes back elevated. Cancel the UAC prompt once: the window stays.
- [ ] Install, back up, clean up and restore the same driver from the window.
- [ ] With two packages in one cleanup, press "Cancel after current package": the second is Skipped.
- [ ] Light and dark themes, 125% and 150% scaling, keyboard only, Narrator on the Cleanup screen.

## 9. Hardware (on a real PC, read-only)

- [ ] Android phone in normal (MTP), ADB and Fastboot mode: check vendor and mode on the USB screen.
- [ ] A non-English Windows, and a device with a non-ASCII name if available.

## 10. Finish

- [ ] `powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$env:ProgramFiles\WinDriverToolkit\install\Uninstall.ps1"` removes the program and keeps `C:\ProgramData\WinDriverToolkit`.
- [ ] Restore the snapshot.
