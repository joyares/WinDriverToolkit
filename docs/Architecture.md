# Architecture and Implementation Proposal

**Status: approved 2026-12-25 and implemented. Differences from the proposal are listed under "As built".**

## Intent

One reliable engine for driver inventory, backup, installation, cleanup and health, with two thin front ends. A wrong removal can leave a PC unbootable, so the design fails closed.

Non-goals are listed in PRD.md. Anti-goals: a set of loose scripts; logic duplicated between GUI and CLI; a "clean all old drivers" button.

## Approaches

### 1. Device and package data

| Option | For | Against |
|---|---|---|
| **A. PnPUtil XML first, CIM fallback (recommended)** | Language-independent, about 5 s, includes package-to-device links | XML switches are undocumented for these commands; needs detection and fallback |
| B. CIM and PnpDevice only | Documented objects | Per-device properties are far too slow; package links are weak |
| C. Native SetupAPI/CfgMgr32 through P/Invoke | Fast, documented, complete | Much C# interop to write and maintain |

A, behind a provider interface, so C can replace it later. If package-to-device links cannot be obtained, cleanup is disabled. Text output of PnPUtil is never parsed (it is localised).

### 2. Elevation

| Option | For | Against |
|---|---|---|
| **A. Start as standard user, "Restart as administrator" (recommended)** | No inter-process channel to attack; simple | Restart loses screen state |
| B. Elevated worker process per operation | Seamless | The request channel must be secured and re-validated |
| C. Always elevated | Simplest | Read-only browsing runs as administrator |

### 3. Code organisation

| Option | For | Against |
|---|---|---|
| **A. One module `WDT` with a manifest and several internal `.psm1` files (recommended)** | One import, one public surface, testable parts | Manifest must list exports |
| B. One independent module per feature | Strong isolation | Version and import-order overhead |
| C. Dot-sourced scripts | Little setup | No boundaries; the "pile of scripts" anti-goal |

## Layers

```
wdt.ps1 (CLI)            Gui/ (XAML + view models)      presentation: no driver logic
        \                    /
         WDT public commands                             application services
  Inventory  Classification  Backup  Install  Cleanup  Health  Report  Sources
                     |
                   Safety        every change is planned and approved here
                     |
                 Providers       the only code that calls pnputil, dism, CIM, registry
                     |
                   Core          config, logging, results, elevation, paths
```

## Proposed layout

```
wdt.ps1                     CLI entry
Start-WDT.ps1               GUI entry
src/WDT/WDT.psd1, WDT.psm1
src/WDT/Core|Providers|Inventory|Classification|Safety|Backup|Install|Cleanup|Health|Report|Sources/
src/Gui/                    Views, view models, themes (after design handoff)
config/                     defaults.json, protection.rules.json, usb-vendors.json, sources.json
tests/Unit|Integration|Safety|Cli|Gui|Fixtures/
docs/
```

## The change pipeline

Every operation that changes the system goes through one path:

1. `New-*Plan` reads fresh data and returns a plan: targets, exact commands, risk class, reasons, recovery step, plan ID (hash of the targets).
2. The front end shows the plan. Dry run stops here.
3. `Invoke-*Plan` needs the plan ID and confirmation. It checks elevation, reads the data again and aborts if any target or association changed.
4. It prepares recovery (export and verify), runs one package at a time, records each outcome, and stops on the first unexpected failure.

## Background work

The GUI runs engine calls in a runspace pool (PowerShell 5.1 has no built-in thread jobs). Progress returns through a thread-safe queue read by a `DispatcherTimer`. Only one system-changing operation runs at a time (named mutex, shared with the CLI). Cancel takes effect between packages; a running PnPUtil or DISM process is never killed.

## Results and errors

Public commands return objects: `Success`, `Code`, `Message`, `Data`, `RebootRequired`, `LogId`. Expected failures are results; programming errors throw. Front ends translate codes into text or exit codes.

## Risks

| Risk | Handling |
|---|---|
| Undocumented PnPUtil XML changes | Capability check at start, fixtures, CIM fallback, cleanup disabled without links |
| Protected package misclassified | Default to PROTECTED on any missing data; no `/force`, no `/uninstall` in normal cleanup |
| Published `oem#.inf` names are reused | Re-check original name, version and catalog hash before acting |
| Elevated run from a user-writable folder | Install under Program Files (Security.md) |
| Behaviour differs on other builds | Test on a retail Windows 11 build in a VM |

## As built

- Entry points are `wdt.ps1` and `src/Gui/App.ps1` (there is no `Start-WDT.ps1`). `src/Gui/Gui.ps1` holds the window logic, `src/Gui/ViewModels/Rows.psm1` the table rows.
- Install, restore and cleanup share `Safety/Plan.psm1`; there are no separate `Install/` or `Cleanup/` command modules beyond `Install/Inf.psm1`.
- The window runs one engine operation at a time in one background runspace. Progress and cancel use a synchronized hashtable polled by a `DispatcherTimer`, not a runspace pool and queue.

## Implementation order

Phases 2 to 10 are in Plan.md. Each feature is written test-first with Pester; engine phases 2 to 8 can proceed without the design handoff, GUI screens cannot.

## Decisions (approved 2026-12-25)

1. Approaches 1A, 2A, 3A.
2. Install Pester 5 for the current user.
3. Initialise a git repository.
4. Data location: `%ProgramData%\WinDriverToolkit` (admin-writable) for backups and history, `%LOCALAPPDATA%\WinDriverToolkit` for unelevated logs; backup folder configurable.
