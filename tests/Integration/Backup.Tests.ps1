BeforeAll { . (Join-Path $PSScriptRoot '..\Fixtures\Fake.ps1') }

Describe 'Backup' {
    BeforeEach {
        $system = New-FakeSystem
        $root = Join-Path $TestDrive ([guid]::NewGuid())
        $context = New-FakeContext $system -Elevated $false -Root $root
    }
    It 'exports selected packages and writes a verified manifest' {
        $r = New-WdtBackup -Context $context -PublishedName 'oem1.inf', 'oem10.inf'
        $r.Code | Should -Be 0
        $path = $r.Data[0].Path
        Join-Path $path 'manifest.json' | Should -Exist
        $m = Get-Content (Join-Path $path 'manifest.json') -Raw | ConvertFrom-Json
        @($m.packages).Count | Should -Be 2
        @($m.packages[0].files).Count | Should -Be 2
        (Test-WdtBackup -Path $path).Code | Should -Be 0
        @(Get-WdtBackup -Context $context)[0].Status | Should -Be 'Verified'
    }
    It 'marks backed up packages in the inventory' {
        [void](New-WdtBackup -Context $context -PublishedName 'oem1.inf')
        $inv = Get-WdtInventory -Context $context
        ($inv.Packages | Where-Object PublishedName -eq 'oem1.inf').BackupAvailable | Should -BeTrue
        ($inv.Packages | Where-Object PublishedName -eq 'oem10.inf').BackupAvailable | Should -BeFalse
    }
    It 'reports <change> as <status>' -ForEach @(
        @{ change = 'a changed file'; status = 'Tampered' }
        @{ change = 'an added file'; status = 'Tampered' }
        @{ change = 'a missing file'; status = 'Tampered' }
        @{ change = 'a missing manifest'; status = 'Incomplete' }
    ) {
        $path = (New-WdtBackup -Context $context -PublishedName 'oem1.inf').Data[0].Path
        $inf = Get-ChildItem $path -Recurse -Filter *.inf | Select-Object -First 1
        switch ($change) {
            'a changed file' { Add-Content $inf.FullName 'x' }
            'an added file' { Set-Content (Join-Path $inf.DirectoryName 'evil.dll') 'x' }
            'a missing file' { Remove-Item $inf.FullName }
            'a missing manifest' { Remove-Item (Join-Path $path 'manifest.json') }
        }
        $r = Test-WdtBackup -Path $path
        $r.Code | Should -Be 8
        $r.Data[0].Status | Should -Be $status
    }
    It 'rejects a manifest path that leaves the backup folder' {
        $path = (New-WdtBackup -Context $context -PublishedName 'oem1.inf').Data[0].Path
        $file = Join-Path $path 'manifest.json'
        $m = Get-Content $file -Raw | ConvertFrom-Json
        $m.packages[0].files[0].path = '..\..\outside.inf'
        $m | ConvertTo-Json -Depth 6 | Set-Content $file -Encoding UTF8
        (Test-WdtBackup -Path $path).Data[0].Status | Should -Be 'Tampered'
    }
    It 'leaves no manifest when an export fails' {
        $system.ExitCodes['/export-driver'] = 2
        $r = New-WdtBackup -Context $context -PublishedName 'oem1.inf'
        $r.Success | Should -BeFalse
        @(Get-ChildItem $context.BackupRoot -Recurse -Filter manifest.json).Count | Should -Be 0
    }
    It 'returns 4 for an unknown package' {
        (New-WdtBackup -Context $context -PublishedName 'oem999.inf').Code | Should -Be 4
    }
    It 'uses DISM to export everything when elevated' {
        $context = New-FakeContext $system -Elevated $true -Root $root
        $r = New-WdtBackup -Context $context -All
        $r.Code | Should -Be 0
        @($system.Calls | Where-Object { $_ -like '/online /export-driver /destination:*' }).Count | Should -Be 1
        $r.Data[0].PackageCount | Should -Be 12
    }
    It 'records the operation in history' {
        [void](New-WdtBackup -Context $context -PublishedName 'oem1.inf')
        $h = @(Get-WdtHistory -Context $context)
        $h[0].Action | Should -Be 'Backup'
        $h[0].Outcome | Should -Be 'Success'
    }
}
