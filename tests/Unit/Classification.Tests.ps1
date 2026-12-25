BeforeAll {
    . (Join-Path $PSScriptRoot '..\Fixtures\Fake.ps1')
    function New-Probe($Id, $Class = 'USB', $Name = 'x', [string[]]$Compatible = @(), $Provider = '') {
        [pscustomobject]@{ InstanceId = $Id; ClassName = $Class; Name = $Name; CompatibleIds = $Compatible; HardwareIds = @(); Provider = $Provider }
    }
}

Describe 'Get-WdtCategory' {
    It '<class> is <category>' -ForEach @(
        @{ class = 'Net'; id = 'PCI\VEN_1'; category = 'Network' }
        @{ class = 'Net'; id = 'ROOT\VPN\0'; category = 'Virtual/VPN' }
        @{ class = 'Bluetooth'; id = 'X'; category = 'Bluetooth' }
        @{ class = 'PrintQueue'; id = 'X'; category = 'Printer/Scanner' }
        @{ class = 'AudioEndpoint'; id = 'X'; category = 'Audio' }
        @{ class = 'Display'; id = 'X'; category = 'Graphics' }
        @{ class = 'Monitor'; id = 'X'; category = 'Display/Monitor' }
        @{ class = 'Firmware'; id = 'X'; category = 'Chipset/System/ACPI' }
        @{ class = 'SCSIAdapter'; id = 'X'; category = 'Storage' }
        @{ class = 'Camera'; id = 'X'; category = 'Camera' }
        @{ class = 'HIDClass'; id = 'X'; category = 'Input/HID' }
        @{ class = 'Biometric'; id = 'X'; category = 'Security' }
        @{ class = 'USB'; id = 'X'; category = 'USB' }
        @{ class = ''; id = 'X'; category = 'Other' }
    ) { Get-WdtCategory (New-Probe $id $class) | Should -Be $category }
}

Describe 'Get-WdtUsbInfo' {
    It 'detects <mode> from <id>' -ForEach @(
        @{ id = 'USB\VID_18D1&PID_4EE7\1'; compat = 'USB\Class_FF&SubClass_42&Prot_01'; vendor = 'Google'; mode = 'ADB'; confidence = 'High' }
        @{ id = 'USB\VID_18D1&PID_D00D\1'; compat = 'USB\Class_FF&SubClass_42&Prot_03'; vendor = 'Google'; mode = 'Fastboot'; confidence = 'High' }
        @{ id = 'USB\VID_05C6&PID_9008\1'; compat = 'X'; vendor = 'Qualcomm'; mode = 'EDL'; confidence = 'High' }
        @{ id = 'USB\VID_0E8D&PID_2000\1'; compat = 'X'; vendor = 'MediaTek'; mode = 'Preloader'; confidence = 'High' }
        @{ id = 'USB\VID_04E8&PID_6860\1'; compat = 'X'; vendor = 'Samsung'; mode = 'Unknown'; confidence = 'Low' }
        @{ id = 'USB\VID_9999&PID_0001\1'; compat = 'USB\Class_FF&SubClass_42&Prot_01'; vendor = 'Other Android'; mode = 'ADB'; confidence = 'Medium' }
    ) {
        $info = Get-WdtUsbInfo (New-Probe $id -Compatible @($compat))
        $info.Vendor | Should -Be $vendor
        $info.Mode | Should -Be $mode
        $info.Confidence | Should -Be $confidence
        $info.IsAndroid | Should -BeTrue
    }
    It 'does not call an unknown USB device a phone' {
        (Get-WdtUsbInfo (New-Probe 'USB\VID_046D&PID_C52B\1')).IsAndroid | Should -BeFalse
    }
    It 'returns nothing for non-USB devices' {
        Get-WdtUsbInfo (New-Probe 'PCI\VEN_8086\1') | Should -BeNullOrEmpty
    }
}
