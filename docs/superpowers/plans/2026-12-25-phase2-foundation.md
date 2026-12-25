# Phase 2 Foundation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans. Executed natively in one session.

**Goal:** A tested engine foundation and CLI shell that later phases add features to.

**Architecture:** One module `WDT` (manifest + internal `.psm1` files). `wdt.ps1` is presentation only.

**Tech Stack:** Windows PowerShell 5.1, Pester 5.

**Spec:** `docs/Architecture.md`, `docs/TRD.md`, `docs/CLI_Reference.md`, `docs/Security.md`

## Global Constraints

- Windows PowerShell 5.1; `Set-StrictMode -Version 2.0`; `.ps1/.psm1/.psd1` files readable by 5.1 (ASCII only).
- No machine-specific paths. No system-changing tool switches in this phase.
- Tools run by full System32 path with arguments as an array.
- Exit codes as in CLI_Reference.md. Test first: see each test fail for the expected reason.
- GUI shell is excluded until the design handoff.
- No commits without the user's request.

## Review Focus

1. Non-ASCII device or vendor names in tool output must survive decoding (Task 4).
2. Arguments with spaces, quotes or trailing backslashes must reach the tool intact (Task 4).
3. A broken or wrong-typed settings file must stop with its path named, not fall back silently (Task 2).
4. Unknown CLI options must give exit 2 and, with `-Json`, still valid JSON (Task 5).
5. A log folder that cannot be written must raise an error, not drop events (Task 3).

## Tasks

### Task 1: Module skeleton and results
Files: `tests/Invoke-Tests.ps1`, `tests/Unit/Result.Tests.ps1`, `src/WDT/WDT.psd1`, `src/WDT/WDT.psm1`, `src/WDT/Core/Result.psm1`
Produces: `New-WdtResult [-Code int] [-Message string] [-Data object[]] [-LogId string]` -> `Success, Code, Message, Data, RebootRequired, LogId`. Codes 0 and 3010 succeed; 3010 sets RebootRequired; Data is always an array.

### Task 2: Configuration
Files: `tests/Unit/Config.Tests.ps1`, `src/WDT/Core/Config.psm1`, `config/defaults.json`
Produces: `Get-WdtConfig -DefaultsPath [-MachinePath] [-UserPath] [-Elevated bool]`. Later files override; user `backupRoot` ignored when elevated; environment variables expanded; missing optional files ignored.

### Task 3: Logging and elevation
Files: `tests/Unit/Log.Tests.ps1`, `tests/Unit/Elevation.Tests.ps1`, `src/WDT/Core/Log.psm1`, `src/WDT/Core/Elevation.psm1`
Produces: `Write-WdtLog -Directory -Level -Module -Event -Message [-OperationId -Target -Command -ExitCode -DurationMs]` (UTF-8 JSON Lines, `wdt-yyyyMMdd.jsonl`); `Test-WdtElevated`; `Assert-WdtElevated -Operation [-Elevated bool]` -> result 0 or 3; `Get-WdtDataRoot [-Elevated bool]`.

### Task 4: Tool provider
Files: `tests/Unit/Tool.Tests.ps1`, `tests/Safety/Tool.Safety.Tests.ps1`, `src/WDT/Providers/Tool.psm1`
Produces: `ConvertTo-WdtArgumentString -Arguments string[]`; `Invoke-WdtTool -Name pnputil -Arguments string[] [-Runner scriptblock]` -> `Path, Arguments, ExitCode, Output, DurationMs`, read-only switches only; `Get-WdtCapability [-Runner]` -> `DeviceXml, DriverXml`.

### Task 5: CLI shell
Files: `tests/Cli/Wdt.Tests.ps1`, `wdt.ps1`
Produces: commands from CLI_Reference.md; `-Help`, `-Json`; exit 0 help, 2 usage, 10 not implemented yet.

### Task 6: Verify and document
Run the whole suite; update Plan.md, Testing.md, CLI_Reference.md, TRD.md to match behaviour.

Each task: write tests, run `tests\Invoke-Tests.ps1`, see the expected failures, implement, run again, all green.
