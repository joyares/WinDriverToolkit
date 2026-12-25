# Testing

**Status: in use.** `tests\Invoke-Tests.ps1`: 258 tests in Unit, Safety, Integration, CLI and GUI suites, all passing as a standard user on the development PC (2026-12-25).

## Tooling

Pester 5 is required. Pester 3.4.0 is built into Windows and uses different syntax. Pester 5.9.1 is installed for the current user. On the development PC the PowerShell Gallery timed out, so it was taken from the nuget.org package (files signed by the Pester maintainer). Normal install:

```powershell
Install-Module Pester -MinimumVersion 5.5 -Scope CurrentUser -Force -SkipPublisherCheck
```

## Method

Test-driven: write one test, run it and see it fail for the expected reason, write the least code to pass, refactor, run the whole suite.

## Suites

| Suite | Content |
|---|---|
| Unit | XML parsing, date and version parsing, categories, Android detection, report formats, configuration |
| Safety | Every PROTECTED rule; missing data gives PROTECTED; stale plan aborts; non-admin blocked; no `/force` ever built; settings cannot relax rules |
| Integration | Engine flows with a fake provider; backup and verify on temporary folders |
| CLI | Run `wdt.ps1` in a child process; check exit codes and JSON |
| GUI smoke | The real window in both themes over a fake system: all screens, Select All, confirmation gate, confirmed run, backup, report, unfinished-operation warning |

## Safety of tests

Providers are replaceable. Tests use a generated fake system (`tests/Fixtures/Fake.ps1`) and fake command runners. `WDT_BLOCK_SYSTEM_CHANGES=1` makes the real runner refuse `/add-driver` and `/delete-driver`. CLI tests read the real system and only preview changes. Real add and delete are tried only by hand, in a disposable VM with a snapshot.

## Coverage of required cases

Administrator and non-administrator (elevation check mocked, plus a manual elevated run); interrupted operations (missing manifest, unfinished log entry, failure midway through a plan); localised Windows (no text parsing; VM check).

## Run

```powershell
.\tests\Invoke-Tests.ps1
```

## Manual checks still open

Nothing elevated has been run and no real driver has been added or removed. Follow [VM_Test_Checklist.md](VM_Test_Checklist.md).
