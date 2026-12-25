Set-StrictMode -Version 2.0
Import-Module (Join-Path $PSScriptRoot 'Log.psm1')

function Write-WdtOperation {
    # Written before and after every operation so an interrupted one is visible.
    param($Context, [string]$OperationId, [string]$Action, [ValidateSet('Start', 'End')][string]$Stage, [string]$Target = '', [string]$Outcome = '')
    Write-WdtLog -Directory $Context.LogDirectory -Level Info -Module 'Operation' -Event "$Action.$Stage" -OperationId $OperationId -Target $Target -Message $Outcome
}

function Get-WdtHistory {
    <# Operations, newest first. Outcome is Unfinished when there is no end entry. #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Context, [string]$Action)
    if (-not (Test-Path -LiteralPath $Context.LogDirectory)) { return }
    $operations = [ordered]@{}
    foreach ($file in (Get-ChildItem -LiteralPath $Context.LogDirectory -Filter 'wdt-*.jsonl' | Sort-Object Name)) {
        foreach ($line in (Get-Content -LiteralPath $file.FullName -Encoding UTF8)) {
            try { $e = $line | ConvertFrom-Json } catch { continue }
            if ($e.module -ne 'Operation') { continue }
            $name, $stage = $e.event -split '\.', 2
            if ($stage -eq 'Start') {
                $operations[$e.operationId] = [pscustomobject]@{ Time = $e.time; Action = $name; Target = $e.target; Outcome = 'Unfinished'; LogId = $e.operationId }
            } elseif ($operations.Contains($e.operationId)) {
                $operations[$e.operationId].Outcome = $e.message
            }
        }
    }
    $all = @($operations.Values)
    [array]::Reverse($all)
    if ($Action) { $all = @($all | Where-Object { $_.Action -eq $Action }) }
    $all
}
