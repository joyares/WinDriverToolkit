Set-StrictMode -Version 2.0
Import-Module (Join-Path $PSScriptRoot '..\Backup\Backup.psm1')
Import-Module (Join-Path $PSScriptRoot '..\Core\History.psm1')

function New-Finding($Severity, $Type, $Name, $Target, $ProblemCode, $PublishedInf, $Signer, $Detail, $Action) {
    [pscustomobject]@{
        Severity = $Severity; Type = $Type; Name = $Name; Target = $Target; ProblemCode = $ProblemCode
        PublishedInf = $PublishedInf; Signer = $Signer; Detail = $Detail; Action = $Action
    }
}

function Get-WdtHealth {
    <# Findings from a snapshot. Driver age is never a finding. #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Snapshot)
    $packages = @{}
    foreach ($p in $Snapshot.Packages) { $packages[$p.PublishedName] = $p }
    foreach ($d in $Snapshot.Devices) {
        if ($d.ProblemCode -eq 28) {
            New-Finding 'Error' 'Missing driver' $d.Name $d.InstanceId 28 $d.PublishedInf $null 'Windows has no driver for this device.' 'Get the driver from the PC or device maker, then install the INF.'
        } elseif ($d.ProblemCode -eq 22) {
            New-Finding 'Info' 'Device error' $d.Name $d.InstanceId 22 $d.PublishedInf $d.Signer 'The device is disabled.' 'Enable it in Device Manager if it should be in use.'
        } elseif ($d.ProblemCode) {
            $severity = 'Error'
            if (-not $d.Present) { $severity = 'Info' }
            New-Finding $severity 'Device error' $d.Name $d.InstanceId $d.ProblemCode $d.PublishedInf $d.Signer "Windows reports problem code $($d.ProblemCode)." 'Check Device Manager; reinstall or update the driver from an official source.'
        }
        if ($d.PublishedInf -match '^oem\d+\.' -and -not $packages.ContainsKey($d.PublishedInf)) {
            New-Finding 'Warning' 'Inconsistency' $d.Name $d.InstanceId $d.ProblemCode $d.PublishedInf $null 'The device refers to a driver package that is not in the store.' 'Reinstall the driver.'
        }
    }
    foreach ($p in ($Snapshot.Packages | Where-Object { -not $_.Signer })) {
        New-Finding 'Warning' 'Unsigned' $p.OriginalName $p.PublishedName 0 $p.PublishedName $null 'Windows reports no signer for this package.' 'Confirm where the package came from.'
    }
}

function Get-WdtSummary {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Context, [Parameter(Mandatory = $true)]$Snapshot)
    $backups = @(Get-WdtBackup -Context $Context)
    $os = [Environment]::OSVersion.Version
    $caption = 'Windows'
    try { $caption = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').EditionID; $caption = "Windows 11 $caption" } catch { Write-Verbose 'Edition unavailable.' }
    [pscustomobject]@{
        Windows          = "$caption $os"
        Architecture     = $env:PROCESSOR_ARCHITECTURE
        PowerShell       = [string]$PSVersionTable.PSVersion
        Elevated         = $Context.Elevated
        Source           = $Snapshot.Source
        DurationMs       = $Snapshot.DurationMs
        LinksAvailable   = $Snapshot.LinksAvailable
        DeviceCount      = @($Snapshot.Devices).Count
        PresentCount     = @($Snapshot.Devices | Where-Object Present).Count
        PackageCount     = @($Snapshot.Packages).Count
        ProblemCount     = @($Snapshot.Devices | Where-Object { $_.Present -and $_.ProblemCode }).Count
        MissingCount     = @($Snapshot.Devices | Where-Object { $_.ProblemCode -eq 28 }).Count
        UnusedCount      = @($Snapshot.Packages | Where-Object { -not @($_.DeviceIds).Count }).Count
        SafeCount        = @($Snapshot.Packages | Where-Object Risk -eq 'SAFE').Count
        SupersededCount  = @($Snapshot.Packages | Where-Object Superseded).Count
        BackupCount      = @($backups | Where-Object Status -eq 'Verified').Count
        IncompleteCount  = @($backups | Where-Object Status -ne 'Verified').Count
        LatestBackup     = if ($backups.Count) { $backups[0].Id } else { $null }
        BackupRoot       = $Context.BackupRoot
        Recent           = @(Get-WdtHistory -Context $Context | Select-Object -First 6)
    }
}
