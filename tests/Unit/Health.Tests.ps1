BeforeAll {
    . (Join-Path $PSScriptRoot '..\Fixtures\Fake.ps1')
    $script:system = New-FakeSystem
    ($script:system.Packages | Where-Object { $_.Name -eq 'oem30.inf' }).Signer = ''
    $script:context = New-FakeContext $script:system -Root $TestDrive
    $script:inv = Get-WdtInventory -Context $script:context
}

Describe 'Get-WdtHealth' {
    BeforeAll { $script:findings = @(Get-WdtHealth -Snapshot $script:inv) }
    It 'reports a missing driver for code 28' {
        $f = @($findings | Where-Object Type -eq 'Missing driver')
        $f.Count | Should -Be 1
        $f[0].Name | Should -Be 'Ethernet Controller'
        $f[0].Severity | Should -Be 'Error'
    }
    It 'reports other problem codes as device errors' {
        ($findings | Where-Object Type -eq 'Device error').ProblemCode | Should -Be 10
    }
    It 'reports an unsigned package' {
        ($findings | Where-Object Type -eq 'Unsigned').PublishedInf | Should -Be 'oem30.inf'
    }
    It 'never reports a driver because it is old' {
        @($findings | Where-Object { $_.PublishedInf -in 'oem124.inf', 'oem1.inf' }).Count | Should -Be 0
    }
    It 'reports a device whose package is not in the list' {
        $s = New-FakeSystem
        $s.Devices += New-FakeDevice 'X\Y\1' 'Ghost' 'USB' 'Started' 'oem77.inf'
        $found = Get-WdtHealth -Snapshot (Get-WdtInventory -Context (New-FakeContext $s -Root $TestDrive))
        ($found | Where-Object Type -eq 'Inconsistency').PublishedInf | Should -Be 'oem77.inf'
    }
    It 'reports the placeholder name Windows shows for a removed package' {
        $s = New-FakeSystem
        $s.Devices += New-FakeDevice 'X\Y\2' 'Orphan' 'Ports' 'Disconnected' 'oem72.---'
        $found = Get-WdtHealth -Snapshot (Get-WdtInventory -Context (New-FakeContext $s -Root $TestDrive))
        ($found | Where-Object PublishedInf -eq 'oem72.---').Type | Should -Be 'Inconsistency'
    }
    It 'treats a disabled device as information' {
        $s = New-FakeSystem
        $s.Devices += New-FakeDevice 'X\Z\1' 'Off' 'USB' 'Problem' '' '' '' 22
        $f = Get-WdtHealth -Snapshot (Get-WdtInventory -Context (New-FakeContext $s -Root $TestDrive)) | Where-Object ProblemCode -eq 22
        $f.Severity | Should -Be 'Info'
    }
}

Describe 'Get-WdtSummary' {
    It 'counts what the dashboard shows' {
        $s = Get-WdtSummary -Context $context -Snapshot $inv
        $s.DeviceCount | Should -Be 10
        $s.PresentCount | Should -Be 8
        $s.PackageCount | Should -Be 12
        $s.ProblemCount | Should -Be 2
        $s.MissingCount | Should -Be 1
        $s.BackupCount | Should -Be 0
    }
}

Describe 'Export-WdtReport' {
    BeforeEach { $out = Join-Path $TestDrive ([guid]::NewGuid()) }
    It 'writes <type> as <format>' -ForEach @(
        foreach ($t in 'Inventory', 'Problems', 'Backups', 'Installs', 'Cleanup', 'Health') {
            foreach ($f in 'Csv', 'Json', 'Txt') { @{ type = $t; format = $f } }
        }
    ) {
        $r = Export-WdtReport -Context $context -Snapshot $inv -Type $type -Format $format -OutDirectory $out
        $r.Code | Should -Be 0
        $r.Data[0].Path | Should -Exist
        $r.Data[0].Path | Should -BeLike "*.$($format.ToLower())"
        if ($format -eq 'Json') { { Get-Content $r.Data[0].Path -Raw | ConvertFrom-Json } | Should -Not -Throw }
    }
    It 'holds the same records in every format' {
        $csv = Export-WdtReport -Context $context -Snapshot $inv -Type Inventory -Format Csv -OutDirectory $out
        $json = Export-WdtReport -Context $context -Snapshot $inv -Type Inventory -Format Json -OutDirectory $out
        @(Import-Csv $csv.Data[0].Path).Count | Should -Be 10
        @((Get-Content $json.Data[0].Path -Raw | ConvertFrom-Json).records).Count | Should -Be 10
    }
    It 'neutralises spreadsheet formulas' {
        $s = New-FakeSystem
        $s.Devices += New-FakeDevice 'X\F\1' '=HYPERLINK("http://x")' 'USB' 'Started' ''
        $c = New-FakeContext $s -Root $TestDrive
        $r = Export-WdtReport -Context $c -Type Inventory -Format Csv -OutDirectory $out
        (Import-Csv $r.Data[0].Path | Where-Object Name -like '*HYPERLINK*').Name | Should -BeLike "'=*"
    }
    It 'redacts the instance part of device IDs' {
        $r = Export-WdtReport -Context $context -Snapshot $inv -Type Inventory -Format Json -OutDirectory $out -Redact
        $ids = (Get-Content $r.Data[0].Path -Raw | ConvertFrom-Json).records.InstanceId
        $ids | Should -Contain 'USB\VID_18D1&PID_4EE7\<redacted>'
    }
}

Describe 'Sources' {
    It 'uses HTTPS for every catalog entry' {
        $all = @(Get-WdtSource)
        $all.Count | Should -BeGreaterOrEqual 14
        $all | ForEach-Object { $_.Url | Should -BeLike 'https://*' }
    }
    It 'suggests vendors that match this computer' {
        $names = @(Get-WdtSource -Snapshot $inv | Where-Object Suggested | ForEach-Object Name)
        $names | Should -Contain 'Intel'
        $names | Should -Contain 'Google'
        $names | Should -Contain 'Qualcomm'
        $names | Should -Not -Contain 'NVIDIA'
    }
    It 'opens only catalog links' {
        $opened = New-Object Collections.ArrayList
        $launcher = { param($u) [void]$opened.Add($u) }.GetNewClosure()
        (Open-WdtSource -Url 'https://evil.example/driver.exe' -Launcher $launcher).Code | Should -Be 5
        (Open-WdtSource -Url (@(Get-WdtSource)[0].Url) -Launcher $launcher).Code | Should -Be 0
        $opened.Count | Should -Be 1
    }
}

Describe 'Save-WdtUserSettings' {
    It 'saves valid values and keeps earlier ones' {
        $c = $context.PSObject.Copy()
        $c.UserSettingsPath = Join-Path $TestDrive 'settings.json'
        (Save-WdtUserSettings -Context $c -Values @{ theme = 'Dark' }).Code | Should -Be 0
        (Save-WdtUserSettings -Context $c -Values @{ redactSerials = $true }).Code | Should -Be 0
        $saved = Get-Content $c.UserSettingsPath -Raw | ConvertFrom-Json
        $saved.theme | Should -Be 'Dark'
        $saved.redactSerials | Should -BeTrue
    }
    It 'rejects an invalid value without writing' {
        $c = $context.PSObject.Copy()
        $c.UserSettingsPath = Join-Path $TestDrive 'bad.json'
        (Save-WdtUserSettings -Context $c -Values @{ theme = 'Purple' }).Code | Should -Be 2
        $c.UserSettingsPath | Should -Not -Exist
    }
}
