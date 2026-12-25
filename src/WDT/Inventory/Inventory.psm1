Set-StrictMode -Version 2.0
Import-Module (Join-Path $PSScriptRoot '..\Providers\Tool.psm1')
Import-Module (Join-Path $PSScriptRoot '..\Classification\Classification.psm1')
Import-Module (Join-Path $PSScriptRoot '..\Safety\Risk.psm1')
Import-Module (Join-Path $PSScriptRoot '..\Backup\Manifest.psm1')

function Get-NodeText($Node, [string]$Path) {
    $found = $Node.SelectSingleNode($Path)
    if ($found -and $found.InnerText.Trim()) { $found.InnerText.Trim() } else { $null }
}
function Get-NodeList($Node, [string]$Path) { @($Node.SelectNodes($Path) | ForEach-Object { $_.InnerText }) }

function ConvertFrom-WdtDriverVersion {
    [CmdletBinding()]
    param([AllowEmptyString()][AllowNull()][string]$Text)
    $date = $null; $version = $null
    if ($Text -and $Text -match '^\s*(\d{2}/\d{2}/\d{4})\s+(\d+(\.\d+){1,3})\s*$') {
        $versionText = $Matches[2]
        $parsed = [DateTime]::MinValue
        if ([DateTime]::TryParseExact($Matches[1], 'MM/dd/yyyy', [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::None, [ref]$parsed)) { $date = $parsed }
        $v = $null
        if ([version]::TryParse($versionText, [ref]$v)) { $version = $v }
    }
    [pscustomobject]@{ Date = $date; Version = $version }
}

function New-DeviceRecord {
    param($Id, $Name, $Manufacturer, $ClassName, $Status, $ProblemCode, $HardwareIds, $CompatibleIds, $PublishedInf, $ExtensionInfs, $Parent, $Service)
    [pscustomobject]@{
        InstanceId = $Id; Name = $Name; Manufacturer = $Manufacturer; ClassName = $ClassName
        Status = $Status; Present = ($Status -ne 'Disconnected'); ProblemCode = $ProblemCode
        HardwareIds = @($HardwareIds); CompatibleIds = @($CompatibleIds)
        PublishedInf = $PublishedInf; ExtensionInfs = @($ExtensionInfs); Parent = $Parent; Service = $Service
        Provider = $null; OriginalName = $null; Version = $null; Date = $null; Signer = $null
        Category = 'Other'; Risk = 'PROTECTED'; RiskReason = 'Inbox driver or no driver'; Usb = $null; BackupAvailable = $false
    }
}

function New-PackageRecord {
    param($PublishedName, $OriginalName, $Provider, $ClassName, $VersionText, $Signer, $DeviceIds)
    $v = ConvertFrom-WdtDriverVersion $VersionText
    [pscustomobject]@{
        PublishedName = $PublishedName; OriginalName = $OriginalName; Provider = $Provider; ClassName = $ClassName
        Version = $v.Version; Date = $v.Date; Signer = $Signer; DeviceIds = @($DeviceIds)
        Category = 'Other'; Risk = 'PROTECTED'; RiskReason = ''; Superseded = $false; BackupAvailable = $false
    }
}

function Get-WdtXmlSnapshot {
    param($Context)
    $drivers = Invoke-WdtTool -Name pnputil -Arguments '/enum-drivers', '/devices', '/format', 'xml' -Runner $Context.Runner
    $devices = Invoke-WdtTool -Name pnputil -Arguments '/enum-devices', '/deviceids', '/drivers', '/services', '/relations', '/format', 'xml' -Runner $Context.Runner
    if ($drivers.ExitCode -ne 0 -or $devices.ExitCode -ne 0) { throw "PnPUtil failed ($($drivers.ExitCode)/$($devices.ExitCode))." }
    $driverXml = [xml]$drivers.Output
    $deviceXml = [xml]$devices.Output
    if ($driverXml.DocumentElement.Name -ne 'PnpUtil' -or $deviceXml.DocumentElement.Name -ne 'PnpUtil') { throw 'Unexpected PnPUtil XML.' }

    $links = @{}
    $details = @{}
    $deviceList = foreach ($n in $deviceXml.SelectNodes('/PnpUtil/Device')) {
        $id = $n.GetAttribute('InstanceId')
        $inf = Get-NodeText $n 'DriverName'
        $extensions = Get-NodeList $n 'ExtensionDriverNames/DriverName'
        foreach ($name in (@($inf) + $extensions | Where-Object { $_ })) {
            if (-not $links.ContainsKey($name)) { $links[$name] = @{} }
            $links[$name][$id] = $true
        }
        $problem = Get-NodeText $n 'ProblemCode'
        $record = New-DeviceRecord -Id $id -Name (Get-NodeText $n 'DeviceDescription') -Manufacturer (Get-NodeText $n 'ManufacturerName') `
            -ClassName (Get-NodeText $n 'ClassName') -Status (Get-NodeText $n 'Status') -ProblemCode $(if ($problem) { [int]$problem } else { 0 }) `
            -HardwareIds (Get-NodeList $n 'HardwareIds/HardwareId') -CompatibleIds (Get-NodeList $n 'CompatibleIds/CompatibleId') `
            -PublishedInf $inf -ExtensionInfs $extensions -Parent (Get-NodeText $n 'Parent') -Service (Get-NodeText $n 'Service')
        foreach ($m in $n.SelectNodes('MatchingDrivers/DriverName')) {
            if ($inf -and $m.GetAttribute('DriverName') -eq $inf -and (Get-NodeText $m 'Status') -match 'Installed') { $details[$id] = $m }
        }
        $record
    }

    $packageList = foreach ($n in $driverXml.SelectNodes('/PnpUtil/Driver')) {
        $name = $n.GetAttribute('DriverName')
        $ids = @{}
        if ($links.ContainsKey($name)) { foreach ($k in $links[$name].Keys) { $ids[$k] = $true } }
        foreach ($d in $n.SelectNodes('Devices/Device')) { $ids[$d.GetAttribute('InstanceId')] = $true }
        New-PackageRecord -PublishedName $name -OriginalName (Get-NodeText $n 'OriginalName') -Provider (Get-NodeText $n 'ProviderName') `
            -ClassName (Get-NodeText $n 'ClassName') -VersionText (Get-NodeText $n 'DriverVersion') -Signer (Get-NodeText $n 'SignerName') -DeviceIds @($ids.Keys)
    }

    $byName = @{}
    foreach ($p in $packageList) { $byName[$p.PublishedName] = $p }
    foreach ($d in $deviceList) {
        if ($d.PublishedInf -and $byName.ContainsKey($d.PublishedInf)) {
            $p = $byName[$d.PublishedInf]
            $d.Provider = $p.Provider; $d.OriginalName = $p.OriginalName; $d.Version = $p.Version; $d.Date = $p.Date; $d.Signer = $p.Signer
        } elseif ($details.ContainsKey($d.InstanceId)) {
            $m = $details[$d.InstanceId]
            $v = ConvertFrom-WdtDriverVersion (Get-NodeText $m 'DriverVersion')
            $d.Provider = Get-NodeText $m 'ProviderName'; $d.Version = $v.Version; $d.Date = $v.Date; $d.Signer = Get-NodeText $m 'SignerName'
            $d.OriginalName = $d.PublishedInf
        }
    }
    @{ Devices = @($deviceList); Packages = @($packageList); LinksAvailable = $true; Source = 'PnPUtil XML' }
}

function Get-WdtCimSnapshot {
    # Fallback when the XML switches are unavailable. Links are incomplete, so cleanup stays disabled.
    $signed = @{}
    foreach ($s in (Get-CimInstance Win32_PnPSignedDriver)) { if ($s.DeviceID) { $signed[$s.DeviceID] = $s } }
    $packages = @{}
    $devices = foreach ($e in (Get-CimInstance Win32_PnPEntity)) {
        $s = $signed[$e.PNPDeviceID]
        $inf = if ($s) { $s.InfName } else { $null }
        $record = New-DeviceRecord -Id $e.PNPDeviceID -Name $e.Name -Manufacturer $e.Manufacturer -ClassName $e.PNPClass `
            -Status $(if ($e.ConfigManagerErrorCode) { 'Problem' } else { 'Started' }) -ProblemCode ([int]$e.ConfigManagerErrorCode) `
            -HardwareIds $e.HardwareID -CompatibleIds $e.CompatibleID -PublishedInf $inf -ExtensionInfs @() -Parent $null -Service $e.Service
        if ($s) {
            $record.Provider = $s.DriverProviderName; $record.Signer = $s.Signer; $record.Date = $s.DriverDate
            $v = $null
            if ([version]::TryParse([string]$s.DriverVersion, [ref]$v)) { $record.Version = $v }
            if ($inf -match '^oem\d+\.inf$' -and -not $packages.ContainsKey($inf)) {
                $p = New-PackageRecord -PublishedName $inf -OriginalName $null -Provider $s.DriverProviderName -ClassName $e.PNPClass -VersionText '' -Signer $s.Signer -DeviceIds @()
                $p.Version = $record.Version; $p.Date = $record.Date
                $packages[$inf] = $p
            }
        }
        $record
    }
    @{ Devices = @($devices); Packages = @($packages.Values); LinksAvailable = $false; Source = 'CIM (limited)' }
}

function Get-WdtInventory {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Context, [switch]$NoFallback)
    $timer = [Diagnostics.Stopwatch]::StartNew()
    try { $data = Get-WdtXmlSnapshot $Context }
    catch {
        if ($NoFallback) { throw "Driver inventory failed: $($_.Exception.Message)" }
        $data = Get-WdtCimSnapshot
    }

    $backedUp = Get-WdtBackedUpNames -BackupRoot $Context.BackupRoot
    $index = @{ ById = @{}; BootPath = (Get-WdtBootPath $data.Devices) }
    foreach ($d in $data.Devices) { $index.ById[$d.InstanceId] = $d }

    foreach ($group in ($data.Packages | Where-Object { $_.OriginalName -and $_.Version } | Group-Object OriginalName, Provider, ClassName | Where-Object { $_.Count -gt 1 })) {
        $newest = ($group.Group | Sort-Object Version -Descending | Select-Object -First 1).Version
        foreach ($p in $group.Group) { $p.Superseded = ($p.Version -lt $newest) }
    }
    foreach ($p in $data.Packages) {
        $r = Get-WdtRisk -Package $p -BootServices $Context.BootServices -LinksAvailable $data.LinksAvailable -BootServicesKnown $Context.BootServicesKnown -Index $index
        $p.Risk = $r.Risk; $p.RiskReason = $r.Reason
        $p.Category = Get-WdtCategory $p
        $p.BackupAvailable = $backedUp.ContainsKey((Get-WdtPackageKey $p))
    }
    $byName = @{}
    foreach ($p in $data.Packages) { $byName[$p.PublishedName] = $p }
    foreach ($d in $data.Devices) {
        $d.Category = Get-WdtCategory $d
        $d.Usb = Get-WdtUsbInfo $d
        if ($d.PublishedInf -and $byName.ContainsKey($d.PublishedInf)) {
            $p = $byName[$d.PublishedInf]
            $d.Risk = $p.Risk; $d.RiskReason = $p.RiskReason; $d.BackupAvailable = $p.BackupAvailable
        }
    }
    [pscustomobject]@{
        Time           = Get-Date
        DurationMs     = $timer.ElapsedMilliseconds
        Source         = $data.Source
        LinksAvailable = $data.LinksAvailable
        Devices        = $data.Devices
        Packages       = $data.Packages
    }
}
