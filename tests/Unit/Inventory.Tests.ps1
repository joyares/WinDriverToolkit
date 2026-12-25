BeforeAll { . (Join-Path $PSScriptRoot '..\Fixtures\Fake.ps1') }

Describe 'ConvertFrom-WdtDriverVersion' {
    It 'splits date and version with invariant culture' {
        $v = ConvertFrom-WdtDriverVersion '03/01/2024 23.40.0.4'
        $v.Date.ToString('yyyy-MM-dd') | Should -Be '2024-03-01'
        $v.Version | Should -Be ([version]'23.40.0.4')
    }
    It 'returns nulls for unusable text: <text>' -ForEach @(@{ text = '' }, @{ text = 'n/a' }) {
        $v = ConvertFrom-WdtDriverVersion $text
        $v.Date | Should -BeNullOrEmpty
        $v.Version | Should -BeNullOrEmpty
    }
}

Describe 'Get-WdtInventory' {
    BeforeAll {
        $script:system = New-FakeSystem
        $script:inv = Get-WdtInventory -Context (New-FakeContext $script:system -Root $TestDrive)
    }
    It 'reads every device and package' {
        $inv.Devices.Count | Should -Be 10
        $inv.Packages.Count | Should -Be 12
        $inv.LinksAvailable | Should -BeTrue
    }
    It 'marks disconnected devices as not present' {
        ($inv.Devices | Where-Object InstanceId -like '*PID_4EE7*').Present | Should -BeFalse
        ($inv.Devices | Where-Object Name -eq 'Intel Wi-Fi 6').Present | Should -BeTrue
    }
    It 'links packages to devices including extensions' {
        ($inv.Packages | Where-Object PublishedName -eq 'oem10.inf').DeviceIds | Should -Be @('PCI\VEN_8086&DEV_2723\1')
        ($inv.Packages | Where-Object PublishedName -eq 'oem50.inf').DeviceIds | Should -Be @('ACPI\INT3532\1')
        @(($inv.Packages | Where-Object PublishedName -eq 'oem1.inf').DeviceIds).Count | Should -Be 0
    }
    It 'fills device driver details from its package' {
        $d = $inv.Devices | Where-Object Name -eq 'Intel Wi-Fi 6'
        $d.Provider | Should -Be 'Intel'
        $d.OriginalName | Should -Be 'netwtw10.inf'
        $d.Version | Should -Be ([version]'23.40.0.4')
    }
    It 'leaves missing values null, not guessed' {
        $d = $inv.Devices | Where-Object Name -eq 'Ethernet Controller'
        $d.PublishedInf | Should -BeNullOrEmpty
        $d.Provider | Should -BeNullOrEmpty
        $d.ProblemCode | Should -Be 28
    }
    It 'fails when PnPUtil fails and CIM is not available' {
        $s = New-FakeSystem; $s.ExitCodes = @{ '/enum-drivers' = 1; '/enum-devices' = 1 }
        { Get-WdtInventory -Context (New-FakeContext $s -Root $TestDrive) -NoFallback } | Should -Throw '*inventory*'
    }
}
