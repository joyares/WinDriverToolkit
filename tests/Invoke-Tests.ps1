#requires -Version 5.1
# Runs the whole test suite with Pester 5 (not the built-in Pester 3.4).
# Safety net: the engine refuses to really add or delete drivers while tests run.
$env:WDT_BLOCK_SYSTEM_CHANGES = '1'
Import-Module Pester -MinimumVersion 5.5 -ErrorAction Stop
$config = New-PesterConfiguration
$config.Run.Path = $PSScriptRoot
$config.Run.Exit = $true
$config.Output.Verbosity = 'Detailed'
Invoke-Pester -Configuration $config
