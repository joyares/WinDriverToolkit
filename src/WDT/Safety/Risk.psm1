# Risk rules (docs/Driver_Management.md). Anything missing or unclear means PROTECTED.
Set-StrictMode -Version 2.0

$script:Rules = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\..\..\config\protection.rules.json') -Raw -Encoding UTF8 | ConvertFrom-Json

function Get-WdtBootPath {
    # Every non-USB disk and volume, and all of their parents.
    param([object[]]$Devices)
    $byId = @{}
    foreach ($d in $Devices) { $byId[$d.InstanceId] = $d }
    $path = @{}
    foreach ($disk in ($Devices | Where-Object { $_.Present -and $script:Rules.diskClasses -contains $_.ClassName -and $_.InstanceId -notmatch '^USB' })) {
        $node = $disk
        while ($node -and -not $path.ContainsKey($node.InstanceId)) {
            $path[$node.InstanceId] = $true
            $node = if ($node.Parent) { $byId[$node.Parent] } else { $null }
        }
    }
    $path
}

function Get-WdtRisk {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Package,
        [AllowEmptyCollection()][object[]]$Devices = @(),
        [AllowEmptyCollection()][string[]]$BootServices = @(),
        [Parameter(Mandatory = $true)][bool]$LinksAvailable,
        [bool]$BootServicesKnown = $true,
        [hashtable]$Index
    )
    function result($risk, $reason) { [pscustomobject]@{ Risk = $risk; Reason = $reason } }

    if ($Package.PublishedName -notmatch '^oem\d+\.inf$') { return result 'PROTECTED' 'Not a third-party package' }
    if (-not $LinksAvailable) { return result 'PROTECTED' 'Device associations could not be read' }
    if (-not $BootServicesKnown) { return result 'PROTECTED' 'Boot-start services could not be read' }
    if (-not $Package.ClassName) { return result 'PROTECTED' 'Setup class is unknown' }
    if ($script:Rules.protectedClasses -contains $Package.ClassName) { return result 'PROTECTED' "Class $($Package.ClassName) is critical" }

    if (-not $Index) {
        $Index = @{ ById = @{}; BootPath = (Get-WdtBootPath $Devices) }
        foreach ($d in $Devices) { $Index.ById[$d.InstanceId] = $d }
    }
    $linked = @()
    foreach ($id in @($Package.DeviceIds)) {
        if (-not $Index.ById.ContainsKey($id)) { return result 'PROTECTED' 'Linked to a device that could not be read' }
        $linked += $Index.ById[$id]
    }
    foreach ($d in $linked) {
        if ($d.Service -and $BootServices -contains $d.Service) { return result 'PROTECTED' "Boot-start service $($d.Service)" }
        if ($Index.BootPath.ContainsKey($d.InstanceId)) { return result 'PROTECTED' 'On the path to a system disk' }
        if ($d.Present -and $d.ClassName -eq 'USB' -and $d.InstanceId -match '^(PCI\\|ACPI\\|USB\\ROOT)') { return result 'PROTECTED' 'Active USB host controller or root hub' }
    }
    if (@($linked | Where-Object { $_.Present }).Count) { return result 'CAUTION' 'A present device uses this package' }
    if ($linked.Count) { return result 'CAUTION' 'A disconnected device is associated with this package' }
    if ($script:Rules.deviceBoundClasses -notcontains $Package.ClassName) {
        return result 'CAUTION' "Class $($Package.ClassName) can be in use without a device link"
    }
    # A single copy may be needed when its hardware is plugged in again.
    if (-not ($Package.PSObject.Properties['Superseded'] -and $Package.Superseded)) {
        return result 'CAUTION' 'No device uses it now, but it is the only newest copy and may be needed again'
    }
    result 'SAFE' 'Unused older version; a newer version of this driver stays in the store'
}
