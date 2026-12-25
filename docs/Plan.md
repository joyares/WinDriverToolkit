# Plan and Progress

A phase is complete only with implementation and verification evidence. "Verified" below means the automated suite (`tests\Invoke-Tests.ps1`, 258 passed, 0 failed, standard user, 2026-12-25) plus the named manual checks. Nothing has been run elevated, and `/add-driver` and `/delete-driver` have never run against the real driver store.

| Phase | Status | Files | Evidence | Still open |
|---|---|---|---|---|
| 0 Environment | Complete | Probe report (kept off the repository) | Probe results recorded | Elevated probes, retail build |
| 1 Documentation | Complete | `docs/` | Proposal approved | |
| 2 Foundation | Complete | `src/WDT/Core`, `Providers`, `wdt.ps1`, `src/Gui` | Unit, CLI, GUI tests | |
| 3 Inventory | Complete | `Inventory/` | Unit tests; live scan: 390 devices, 170 packages | Non-ASCII names |
| 4 USB and Android | Implemented | `Classification/`, `config/usb-vendors.json` | Unit tests; live list on this PC | Vendor IDs not confirmed against phones |
| 5 Other drivers | Complete | `Classification/` | Unit tests | |
| 6 Backup and restore | Implemented | `Backup/`, `Safety/` | Integration tests; one real package exported and verified | DISM export and real restore (elevated, VM) |
| 7 Install and cleanup | Implemented | `Install/`, `Safety/` | Safety tests with a fake runner; real previews | Real add and remove (VM) |
| 8 Health and reports | Complete | `Health/`, `Report/` | Unit and CLI tests; live health check | |
| 9 Online sources | Complete | `Sources/`, `config/sources.json` | Unit tests; URLs checked with curl | Surface, Windows, Intel, Lenovo, Dell, Acer pages refused or timed out the automated check |
| GUI | Implemented | `src/Gui` | Smoke tests in both themes; screenshots on fake and real data; background scan returns to the window in under 50 ms | Hand testing with mouse and keyboard, scaling, screen reader, restart as administrator |
| 10 QA and release | Implemented | `build/`, `install/`, `README.md` | Package, install and uninstall tests in temporary folders | Program Files install, VM test, code signing |

## Known issues

- SAFE is limited to unused older versions; versions are compared, not hardware IDs (Driver_Management.md).
- Backup verification checks hashes, not catalog signatures.
- The development folder is writable by all users; install under Program Files before elevating.
- Design items not built are listed in UI_Spec.md.
- The git repository has no commits.

## Next

Run VM_Test_Checklist.md in a Windows 11 VM.
