Set-StrictMode -Version 2.0

$script:ConfigRoot = Join-Path $PSScriptRoot '..\..\..\config'
$script:Usb = Get-Content -LiteralPath (Join-Path $script:ConfigRoot 'usb-vendors.json') -Raw -Encoding UTF8 | ConvertFrom-Json

$script:CategoryByClass = @{
    'Net' = 'Network'; 'Bluetooth' = 'Bluetooth'
    'Printer' = 'Printer/Scanner'; 'PrintQueue' = 'Printer/Scanner'; 'Image' = 'Printer/Scanner'
    'MEDIA' = 'Audio'; 'AudioEndpoint' = 'Audio'; 'AudioProcessingObject' = 'Audio'
    'Display' = 'Graphics'; 'Monitor' = 'Display/Monitor'
    'System' = 'Chipset/System/ACPI'; 'Computer' = 'Chipset/System/ACPI'; 'Processor' = 'Chipset/System/ACPI'; 'Firmware' = 'Chipset/System/ACPI'
    'SCSIAdapter' = 'Storage'; 'HDC' = 'Storage'; 'DiskDrive' = 'Storage'; 'Volume' = 'Storage'; 'CDROM' = 'Storage'
    'Camera' = 'Camera'
    'Keyboard' = 'Input/HID'; 'Mouse' = 'Input/HID'; 'HIDClass' = 'Input/HID'
    'SecurityDevices' = 'Security'; 'Biometric' = 'Security'; 'SmartCardReader' = 'Security'
    'USB' = 'USB'; 'USBDevice' = 'USB'; 'AndroidUsbDeviceClass' = 'USB'; 'WPD' = 'USB'; 'Ports' = 'USB'
}

function Get-WdtCategory {
    <# Works on devices (InstanceId, Name) and on packages (class only). #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Item)
    $class = [string]$Item.ClassName
    $id = ''
    if ($Item.PSObject.Properties['InstanceId']) { $id = [string]$Item.InstanceId }
    $name = ''
    if ($Item.PSObject.Properties['Name']) { $name = [string]$Item.Name }
    if ($class -eq 'Net' -and ($id -match '^(ROOT|SWD)\\' -or $name -match 'VPN|Virtual|\bTAP\b')) { return 'Virtual/VPN' }
    if ($class -eq 'SoftwareDevice' -and $name -match 'VPN|Virtual') { return 'Virtual/VPN' }
    if ($class -and $script:CategoryByClass.ContainsKey($class)) { return $script:CategoryByClass[$class] }
    'Other'
}

function Get-WdtUsbInfo {
    <# Vendor, mode and confidence for a USB device. A vendor ID alone never proves a phone. #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Device)
    $id = [string]$Device.InstanceId
    if ($id -notmatch '^USB\\') { return $null }
    $vid = ''; $productId = ''
    if ($id -match 'VID_([0-9A-F]{4})') { $vid = $Matches[1].ToUpperInvariant() }
    if ($id -match 'PID_([0-9A-F]{4})') { $productId = $Matches[1].ToUpperInvariant() }

    $vendor = ''
    foreach ($v in $script:Usb.vendors) { if ($v.vid -eq $vid) { $vendor = $v.name } }

    $mode = 'Unknown'; $confidence = 'Low'; $reason = ''
    $ids = @($Device.CompatibleIds) + @($Device.HardwareIds) -join ';'
    if ($ids -match 'Class_FF&SubClass_42&Prot_01') { $mode = 'ADB' }
    elseif ($ids -match 'Class_FF&SubClass_42&Prot_03') { $mode = 'Fastboot' }
    if ($mode -ne 'Unknown') {
        $confidence = 'High'; $reason = "Android $mode interface signature"
        if (-not $vendor) { $vendor = 'Other Android'; $confidence = 'Medium' }
    } else {
        foreach ($m in $script:Usb.modes) {
            if ($m.vid -eq $vid -and $m.pid -eq $productId) { $mode = $m.mode; $confidence = 'High'; $reason = "Known $($m.mode) product ID" }
        }
        if ($mode -eq 'Unknown' -and $Device.ClassName -eq 'WPD') { $mode = 'MTP' }
        if (-not $reason -and $vendor) { $reason = 'Vendor ID only; may not be a phone' }
    }
    if (-not $vendor -and $Device.Name -match '\bNothing\b') { $vendor = 'Nothing'; $reason = 'Name only' }
    [pscustomobject]@{
        Vendor     = $vendor
        Mode       = $mode
        Confidence = $confidence
        Reason     = $reason
        VidPid     = "${vid}:$productId"
        IsAndroid  = [bool]$vendor
    }
}
