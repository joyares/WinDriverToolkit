# Driver Management Rules

**Beta: adding and removing packages has not yet been tried on a real driver store.**

## Device categories

Primary key is the setup class; hardware and compatible IDs refine it.

| Category | Classes and signals |
|---|---|
| Network | `Net` with a physical bus |
| Virtual/VPN | `Net` with enumerator `ROOT`/`SWD` or a VPN provider; `SoftwareDevice` virtual devices |
| Bluetooth | `Bluetooth` |
| Printer/Scanner | `Printer`, `PrintQueue`, `Image` |
| Audio | `MEDIA`, `AudioEndpoint`, `AudioProcessingObject` |
| Graphics | `Display` |
| Display/Monitor | `Monitor` |
| Chipset / System / ACPI | `System`, `Computer`, `Processor`, `Firmware` |
| Storage | `SCSIAdapter`, `HDC`, `DiskDrive`, `Volume`, `CDROM` |
| Camera | `Camera` |
| Input/HID | `Keyboard`, `Mouse`, `HIDClass` |
| Security | `SecurityDevices`, `Biometric`, `SmartCardReader` |
| USB and Android | `USB`, `USBDevice`, `AndroidUsbDeviceClass`, `WPD`, `Ports` |

## Android detection

Interface signature (high confidence): compatible ID `USB\Class_FF&SubClass_42&Prot_01` is ADB, `Prot_03` is fastboot.

| Vendor | USB VID | Note |
|---|---|---|
| Google | 18D1 | Also used by other brands in fastboot mode |
| Samsung | 04E8 | Also non-phone products |
| Xiaomi / Redmi / POCO | 2717 | |
| Qualcomm | 05C6 | PID 9008 is EDL |
| MediaTek | 0E8D | PID 0003 boot ROM, 2000 preloader |
| Vivo / iQOO | 2D95 | |
| OPPO / Realme | 22D9 | |
| OnePlus | 2A70 | Some models use other IDs |
| Motorola | 22B8 | |
| Nothing | unconfirmed | Confirm from a real device |

These IDs come from general knowledge and must be checked against real devices or vendor INFs. Results carry a confidence (High, Medium, Low). A VID alone never proves a phone. EDL and preloader devices appear only briefly, so detection needs a manual rescan or watch mode.

## Risk classification

Evaluated in order; the first match wins. **Missing or contradictory data means PROTECTED.**

**PROTECTED** — not removable through cleanup:
- inbox (non-`oem#`) package;
- class is System, Computer, Processor, Firmware, SCSIAdapter, HDC, DiskDrive, Volume or SecurityDevices;
- an associated device's service is boot-start (`Start=0`);
- a present device lies on the parent chain of the system or boot disk;
- an active USB host controller.

**CAUTION** — explicit per-package confirmation and a verified export first:
- any present device uses it (including Net, audio, printer, Bluetooth, GPU);
- any disconnected device is associated with it;
- it is referenced as an extension driver;
- it is unused and is the only newest copy of that driver (no newer version of the same original INF, provider and class is in the store), so it may be needed when the hardware returns;
- it is unused, but its class is not in `deviceBoundClasses` (`config/protection.rules.json`), for example printer packages and network filters: these can be in use without a device link.

**SAFE** — all of: third-party package; not PROTECTED or CAUTION; class is device-bound; association data was read successfully and is empty; a newer version of the same driver stays in the store. SAFE still means preview, confirmation and export.

Versions are compared, not hardware IDs: a newer version can drop support for an older device, which is why the export is kept.

## Older versions

Packages are grouped by original INF name, provider and class. A lower version is labelled "superseded candidate". It may differ by architecture or hardware, so it is never called outdated for that. An unused superseded copy can be SAFE (see above); age or date never changes the risk class. Nothing is called outdated because of its date.

## Disconnected devices

Listed for information. The toolkit does not remove device entries in v1.

## Backup

One folder per backup: `manifest.json` plus one sub-folder per package. The manifest holds tool version, OS build, architecture, time, and for each package the published and original names, version, class, hardware IDs and SHA-256 of every file. It is written last; a folder without it is incomplete. Verification checks the file list and hashes. It does not check catalog signatures; the plan preview shows the signature of each INF and Windows enforces signing when it is added.

## Restore and install

Preview lists INF, provider, class, version, signature, architecture, matching present devices and the exact command. Recursive scans show every INF and let the user select. Restore verifies the backup, then uses `pnputil /add-driver`, adding `/install` only if chosen. Published names change on restore.

## Removal

`pnputil /delete-driver oem#.inf` without `/force` and without `/uninstall`, so Windows also refuses packages in use.

## Recovery

Before cleanup: verified export of the affected packages. No system restore point is created; make one yourself if you want it. Recovery is re-adding the export. It is not guaranteed, and there is no automatic rollback. For network drivers, the export matters because downloading a replacement may be impossible.

## Health

| Finding | Source |
|---|---|
| Missing driver | Problem code 28 |
| Device error | Other non-zero problem codes; disabled (22) is reported as information |
| Unsigned | Third-party package with no signer |
| Inconsistency | Device references an `oem` package that is not in the store (including names like `oem72.---`) |

## Online discovery

A shipped catalog maps vendors to official support pages (Microsoft, Intel, AMD, NVIDIA, Qualcomm, Realtek, MediaTek, Samsung, Google, Lenovo, Dell, HP, ASUS, Acer), with Windows Update first. The toolkit suggests a link from the hardware vendor ID or PC maker and opens it in the browser. `config/sources.json` records which URLs answered an automated check on 2026-12-25; the rest are marked in the window. No scraping, downloading or installing.
