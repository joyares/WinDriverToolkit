BeforeAll {
    . (Join-Path $PSScriptRoot '..\Fixtures\Fake.ps1')
    $script:context = New-FakeContext (New-FakeSystem) -Root $TestDrive
    $script:inv = Get-WdtInventory -Context $script:context
}

Describe 'Package risk' {
    It '<name> is <risk>: <why>' -ForEach @(
        @{ name = 'oem5.inf'; risk = 'PROTECTED'; why = 'storage controller' }
        @{ name = 'oem22.inf'; risk = 'PROTECTED'; why = 'System class' }
        @{ name = 'oem10.inf'; risk = 'CAUTION'; why = 'active network adapter' }
        @{ name = 'oem50.inf'; risk = 'CAUTION'; why = 'extension in use' }
        @{ name = 'oem124.inf'; risk = 'CAUTION'; why = 'disconnected phone' }
        @{ name = 'oem2.inf'; risk = 'CAUTION'; why = 'printer drivers work without a device link' }
        @{ name = 'oem4.inf'; risk = 'CAUTION'; why = 'filter and service classes work without a device' }
        @{ name = 'oem1.inf'; risk = 'SAFE'; why = 'unused, and a newer version stays' }
        @{ name = 'oem3.inf'; risk = 'CAUTION'; why = 'unused but the only newest copy' }
    ) {
        $p = $inv.Packages | Where-Object PublishedName -eq $name
        $p.Risk | Should -Be $risk
        $p.RiskReason | Should -Not -BeNullOrEmpty
    }
    It 'protects a package whose device uses a boot-start service' {
        $p = [pscustomobject]@{ PublishedName = 'oem9.inf'; ClassName = 'USB'; DeviceIds = @('A') }
        $d = [pscustomobject]@{ InstanceId = 'A'; Service = 'disk'; Present = $false; ClassName = 'USB'; Parent = '' }
        (Get-WdtRisk -Package $p -Devices @($d) -BootServices @('disk') -LinksAvailable $true).Risk | Should -Be 'PROTECTED'
    }
    It 'protects a package on the path to the boot disk' {
        $p = [pscustomobject]@{ PublishedName = 'oem9.inf'; ClassName = 'USB'; DeviceIds = @('BRIDGE') }
        $devices = @(
            [pscustomobject]@{ InstanceId = 'BRIDGE'; Service = 'x'; Present = $true; ClassName = 'USB'; Parent = '' }
            [pscustomobject]@{ InstanceId = 'SCSI\D'; Service = 'y'; Present = $true; ClassName = 'DiskDrive'; Parent = 'BRIDGE' }
        )
        (Get-WdtRisk -Package $p -Devices $devices -BootServices @() -LinksAvailable $true).Risk | Should -Be 'PROTECTED'
    }
    It 'protects everything when links are unavailable' {
        $p = [pscustomobject]@{ PublishedName = 'oem1.inf'; ClassName = 'USB'; DeviceIds = @() }
        (Get-WdtRisk -Package $p -Devices @() -BootServices @('a') -LinksAvailable $false).Risk | Should -Be 'PROTECTED'
    }
    It 'protects when boot services could not be read' {
        $p = [pscustomobject]@{ PublishedName = 'oem1.inf'; ClassName = 'USB'; DeviceIds = @() }
        (Get-WdtRisk -Package $p -Devices @() -BootServices @() -LinksAvailable $true -BootServicesKnown $false).Risk | Should -Be 'PROTECTED'
    }
    It 'protects a package that is not third-party: <name>' -ForEach @(@{ name = 'disk.inf' }, @{ name = 'oem1.inf.bak' }) {
        $p = [pscustomobject]@{ PublishedName = $name; ClassName = 'USB'; DeviceIds = @() }
        (Get-WdtRisk -Package $p -Devices @() -BootServices @() -LinksAvailable $true).Risk | Should -Be 'PROTECTED'
    }
    It 'protects a package that names a device we cannot see' {
        $p = [pscustomobject]@{ PublishedName = 'oem1.inf'; ClassName = 'USB'; DeviceIds = @('GONE') }
        (Get-WdtRisk -Package $p -Devices @() -BootServices @() -LinksAvailable $true).Risk | Should -Be 'PROTECTED'
    }
    It 'labels only the older version as superseded' {
        ($inv.Packages | Where-Object PublishedName -eq 'oem1.inf').Superseded | Should -BeTrue
        ($inv.Packages | Where-Object PublishedName -eq 'oem3.inf').Superseded | Should -BeFalse
    }
    It 'never makes a superseded package of another class SAFE' {
        $p = [pscustomobject]@{ PublishedName = 'oem9.inf'; ClassName = 'Printer'; DeviceIds = @(); Superseded = $true }
        (Get-WdtRisk -Package $p -Devices @() -BootServices @('a') -LinksAvailable $true).Risk | Should -Be 'CAUTION'
    }
}
