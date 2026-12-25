Set-StrictMode -Version 2.0
Import-Module (Join-Path $PSScriptRoot '..\Core\Result.psm1')
Import-Module (Join-Path $PSScriptRoot '..\Core\History.psm1')
Import-Module (Join-Path $PSScriptRoot '..\Inventory\Inventory.psm1')
Import-Module (Join-Path $PSScriptRoot '..\Backup\Backup.psm1')
Import-Module (Join-Path $PSScriptRoot '..\Health\Health.psm1')

function Protect-DeviceId([string]$Id) {
    if ($Id -match '^(.+\\.+)\\[^\\]+$') { "$($Matches[1])\<redacted>" } else { $Id }
}

function ConvertTo-FlatValue($Value) {
    if ($null -eq $Value) { return '' }
    if ($Value -is [datetime]) { return $Value.ToString('yyyy-MM-dd') }
    if ($Value -is [array]) { return ($Value -join '; ') }
    [string]$Value
}

function Get-ReportRecords($Context, $Snapshot, [string]$Type) {
    switch ($Type) {
        'Inventory' {
            $Snapshot.Devices | Select-Object Name, Manufacturer, ClassName, Category, Provider, Version, Date, PublishedInf, OriginalName,
            HardwareIds, InstanceId, Status, Present, ProblemCode, Signer, BackupAvailable, Risk
        }
        'Problems' { $Snapshot.Devices | Where-Object { $_.ProblemCode } | Select-Object Name, ClassName, ProblemCode, Status, PublishedInf, InstanceId, HardwareIds }
        'Health' { Get-WdtHealth -Snapshot $Snapshot | Select-Object Severity, Type, Name, ProblemCode, PublishedInf, Signer, Detail, Action, Target }
        'Backups' {
            $history = @(Get-WdtHistory -Context $Context -Action 'Backup')
            $folders = @(Get-WdtBackup -Context $Context)
            $history | Select-Object Time, Action, Target, Outcome, LogId
            $folders | ForEach-Object { [pscustomobject]@{ Time = $_.Id; Action = 'Backup folder'; Target = $_.Path; Outcome = $_.Status; LogId = '' } }
        }
        'Installs' { Get-WdtHistory -Context $Context | Where-Object { $_.Action -in 'Install', 'Restore' } }
        'Cleanup' { Get-WdtHistory -Context $Context -Action 'Cleanup' }
    }
}

function Export-WdtReport {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Context,
        [Parameter(Mandatory = $true)][ValidateSet('Inventory', 'Problems', 'Backups', 'Installs', 'Cleanup', 'Health')][string]$Type,
        [Parameter(Mandatory = $true)][ValidateSet('Csv', 'Json', 'Txt')][string]$Format,
        [Parameter(Mandatory = $true)][string]$OutDirectory,
        $Snapshot,
        [switch]$Redact
    )
    if (-not $Snapshot -and $Type -in 'Inventory', 'Problems', 'Health') { $Snapshot = Get-WdtInventory -Context $Context }
    $records = @(Get-ReportRecords $Context $Snapshot $Type | Where-Object { $null -ne $_ })
    if ($Redact) {
        $records = @($records | ForEach-Object {
                $copy = $_.PSObject.Copy()
                foreach ($name in 'InstanceId', 'Target') {
                    if ($copy.PSObject.Properties[$name]) { $copy.$name = Protect-DeviceId ([string]$copy.$name) }
                }
                $copy
            })
    }
    [void][IO.Directory]::CreateDirectory($OutDirectory)
    $path = Join-Path $OutDirectory ('wdt-{0}-{1}.{2}' -f $Type.ToLowerInvariant(), (Get-Date -Format 'yyyyMMdd-HHmmss-fff'), $Format.ToLowerInvariant())
    switch ($Format) {
        'Json' {
            $body = [ordered]@{ report = $Type; createdUtc = [DateTime]::UtcNow.ToString('o'); count = $records.Count; records = $records }
            ConvertTo-Json -InputObject $body -Depth 6 | Set-Content -LiteralPath $path -Encoding UTF8
        }
        'Csv' {
            $rows = @($records | ForEach-Object {
                    $row = [ordered]@{}
                    foreach ($property in $_.PSObject.Properties) {
                        $text = ConvertTo-FlatValue $property.Value
                        # A leading = + - @ would be run as a formula by spreadsheet programs.
                        if ($text -match '^[=+\-@\t\r]') { $text = "'$text" }
                        $row[$property.Name] = $text
                    }
                    [pscustomobject]$row
                })
            if ($rows.Count) { $rows | Export-Csv -LiteralPath $path -NoTypeInformation -Encoding UTF8 }
            else { Set-Content -LiteralPath $path -Value '' -Encoding UTF8 }
        }
        'Txt' {
            $lines = @("WinDriver Toolkit - $Type report", "Records: $($records.Count)", '')
            foreach ($record in $records) {
                foreach ($property in $record.PSObject.Properties) { $lines += '{0,-16}: {1}' -f $property.Name, (ConvertTo-FlatValue $property.Value) }
                $lines += ''
            }
            Set-Content -LiteralPath $path -Value $lines -Encoding UTF8
        }
    }
    New-WdtResult -Message "Saved $($records.Count) record(s) to $path." -Data ([pscustomobject]@{ Path = $path; Count = $records.Count })
}
