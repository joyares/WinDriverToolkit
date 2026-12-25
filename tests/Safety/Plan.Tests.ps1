BeforeAll {
    . (Join-Path $PSScriptRoot '..\Fixtures\Fake.ps1')
    function Get-ChangeCall($System) { @($System.Calls | Where-Object { $_ -match '^/(add|delete)-driver' }) }
}

Describe 'Cleanup plan' {
    BeforeEach {
        $system = New-FakeSystem
        $root = Join-Path $TestDrive ([guid]::NewGuid())
        $context = New-FakeContext $system -Root $root
    }
    It 'builds the exact command without force or uninstall' {
        $plan = (New-WdtCleanupPlan -Context $context -PublishedName 'oem1.inf').Data[0]
        $plan.Items[0].Command -join ' ' | Should -Be '/delete-driver oem1.inf'
        $plan.Id | Should -Match '^[0-9a-f]{16}$'
        Get-ChangeCall $system | Should -BeNullOrEmpty
    }
    It 'refuses a protected package' {
        $r = New-WdtCleanupPlan -Context $context -PublishedName 'oem1.inf', 'oem5.inf'
        $r.Code | Should -Be 5
        $r.Data.Count | Should -Be 0
    }
    It 'returns 4 for an unknown package' {
        (New-WdtCleanupPlan -Context $context -PublishedName 'oem999.inf').Code | Should -Be 4
    }
    It 'exports and verifies before deleting' {
        $plan = (New-WdtCleanupPlan -Context $context -PublishedName 'oem1.inf').Data[0]
        $r = Invoke-WdtPlan -Context $context -Plan $plan -PlanId $plan.Id
        $r.Code | Should -Be 0
        $calls = @($system.Calls | Where-Object { $_ -match '^/(export|delete)-driver' })
        $calls[0] | Should -BeLike '/export-driver oem1.inf *'
        $calls[1] | Should -Be '/delete-driver oem1.inf'
        @(Get-WdtBackup -Context $context)[0].Status | Should -Be 'Verified'
    }
    It 'does not delete when the recovery export fails' {
        $plan = (New-WdtCleanupPlan -Context $context -PublishedName 'oem1.inf').Data[0]
        $system.ExitCodes['/export-driver'] = 2
        (Invoke-WdtPlan -Context $context -Plan $plan -PlanId $plan.Id).Success | Should -BeFalse
        Get-ChangeCall $system | Should -BeNullOrEmpty
    }
    It 'needs elevation' {
        $plan = (New-WdtCleanupPlan -Context $context -PublishedName 'oem1.inf').Data[0]
        $user = New-FakeContext $system -Elevated $false -Root $root
        (Invoke-WdtPlan -Context $user -Plan $plan -PlanId $plan.Id).Code | Should -Be 3
        Get-ChangeCall $system | Should -BeNullOrEmpty
    }
    It 'needs the matching plan ID' {
        $plan = (New-WdtCleanupPlan -Context $context -PublishedName 'oem1.inf').Data[0]
        (Invoke-WdtPlan -Context $context -Plan $plan -PlanId 'wrong').Code | Should -Be 6
        Get-ChangeCall $system | Should -BeNullOrEmpty
    }
    It 'needs every CAUTION package acknowledged' {
        $plan = (New-WdtCleanupPlan -Context $context -PublishedName 'oem10.inf').Data[0]
        (Invoke-WdtPlan -Context $context -Plan $plan -PlanId $plan.Id).Code | Should -Be 6
        Get-ChangeCall $system | Should -BeNullOrEmpty
        (Invoke-WdtPlan -Context $context -Plan $plan -PlanId $plan.Id -Acknowledge 'oem10.inf').Code | Should -Be 0
    }
    It 'stops with 9 when a device appeared after the preview' {
        $plan = (New-WdtCleanupPlan -Context $context -PublishedName 'oem1.inf').Data[0]
        $system.Devices += New-FakeDevice 'USB\VID_1111&PID_2222\1' 'Plugged in later' 'USB' 'Started' 'oem1.inf'
        (Invoke-WdtPlan -Context $context -Plan $plan -PlanId $plan.Id).Code | Should -Be 9
        Get-ChangeCall $system | Should -BeNullOrEmpty
    }
    It 'stops with 9 when the published name now means another package' {
        $plan = (New-WdtCleanupPlan -Context $context -PublishedName 'oem1.inf').Data[0]
        ($system.Packages | Where-Object { $_.Name -eq 'oem1.inf' }).Original = 'different.inf'
        (Invoke-WdtPlan -Context $context -Plan $plan -PlanId $plan.Id).Code | Should -Be 9
        Get-ChangeCall $system | Should -BeNullOrEmpty
    }
    It 'stops at the first failure and reports what happened' {
        $plan = (New-WdtCleanupPlan -Context $context -PublishedName 'oem1.inf', 'oem3.inf').Data[0]
        $system.ExitCodes['/delete-driver'] = 2
        $r = Invoke-WdtPlan -Context $context -Plan $plan -PlanId $plan.Id -Acknowledge 'oem3.inf'
        $r.Success | Should -BeFalse
        @(Get-ChangeCall $system).Count | Should -Be 1
        @($r.Data | Where-Object Outcome -eq 'Failed').Count | Should -Be 1
        @($r.Data | Where-Object Outcome -eq 'Skipped').Count | Should -Be 1
    }
    It 'stops between packages when cancelled' {
        $plan = (New-WdtCleanupPlan -Context $context -PublishedName 'oem1.inf', 'oem3.inf').Data[0]
        $r = Invoke-WdtPlan -Context $context -Plan $plan -PlanId $plan.Id -Acknowledge 'oem3.inf' -CancelRequested { @($system.Calls | Where-Object { $_ -like '/delete-driver*' }).Count -ge 1 }
        $r.Code | Should -Be 6
        @(Get-ChangeCall $system).Count | Should -Be 1
    }
}

Describe 'Install and restore plans' {
    BeforeEach {
        $system = New-FakeSystem
        $root = Join-Path $TestDrive ([guid]::NewGuid())
        $context = New-FakeContext $system -Root $root
        $source = Join-Path $root 'src'
        [void](New-Item -ItemType Directory -Force (Join-Path $source 'sub'))
        $inf = @'
[Version]
Signature="$Windows NT$"
Class=USBDevice
Provider=%mfg%
CatalogFile=demo.cat
DriverVer=01/15/2024,2.3.4.5

[Manufacturer]
%mfg%=Models,NTamd64,NTarm64

[Models.NTamd64]
%dev%=Install, USB\VID_18D1&PID_4EE7

[Strings]
mfg="Contoso Ltd"
dev="Demo"
'@
        Set-Content (Join-Path $source 'demo.inf') $inf
        Set-Content (Join-Path $source 'sub\other.inf') $inf
    }
    It 'reads provider, class, version and architectures from an INF' {
        $i = Get-WdtInfInfo -Path (Join-Path $source 'demo.inf')
        $i.Provider | Should -Be 'Contoso Ltd'
        $i.ClassName | Should -Be 'USBDevice'
        $i.Version | Should -Be ([version]'2.3.4.5')
        $i.Architectures | Should -Be @('NTamd64', 'NTarm64')
        $i.HardwareIds | Should -Contain 'USB\VID_18D1&PID_4EE7'
        $i.Signature | Should -Be 'Unsigned'
    }
    It 'lists subfolders only with -Recurse' {
        @(Find-WdtInf -Path $source).Count | Should -Be 1
        @(Find-WdtInf -Path $source -Recurse).Count | Should -Be 2
    }
    It 'previews exactly what it runs' {
        $plan = (New-WdtInstallPlan -Context $context -Path (Join-Path $source 'demo.inf') -Install).Data[0]
        $plan.Items[0].Command | Should -Be @('/add-driver', (Join-Path $source 'demo.inf'), '/install')
        Invoke-WdtPlan -Context $context -Plan $plan -PlanId $plan.Id -Acknowledge (Join-Path $source 'demo.inf') | Select-Object -Expand Code | Should -Be 0
        @(Get-ChangeCall $system) | Should -Be @($plan.Items[0].Command -join ' ')
    }
    It 'needs an unsigned INF to be acknowledged' {
        $plan = (New-WdtInstallPlan -Context $context -Path (Join-Path $source 'demo.inf')).Data[0]
        (Invoke-WdtPlan -Context $context -Plan $plan -PlanId $plan.Id).Code | Should -Be 6
    }
    It 'stops with 9 when the INF changed after the preview' {
        $file = Join-Path $source 'demo.inf'
        $plan = (New-WdtInstallPlan -Context $context -Path $file).Data[0]
        Add-Content $file '; changed'
        (Invoke-WdtPlan -Context $context -Plan $plan -PlanId $plan.Id -Acknowledge $file).Code | Should -Be 9
        Get-ChangeCall $system | Should -BeNullOrEmpty
    }
    It 'reports a reboot request' {
        $file = Join-Path $source 'demo.inf'
        $plan = (New-WdtInstallPlan -Context $context -Path $file).Data[0]
        $system.ExitCodes['/add-driver'] = 3010
        $r = Invoke-WdtPlan -Context $context -Plan $plan -PlanId $plan.Id -Acknowledge $file
        $r.Code | Should -Be 3010
        $r.RebootRequired | Should -BeTrue
    }
    It 'returns 4 when there is no INF' {
        (New-WdtInstallPlan -Context $context -Path (Join-Path $root 'nothing')).Code | Should -Be 4
    }
    It 'restores from a verified backup and refuses a tampered one' {
        $backup = (New-WdtBackup -Context $context -PublishedName 'oem1.inf').Data[0]
        $plan = (New-WdtRestorePlan -Context $context -BackupId $backup.Id).Data[0]
        $plan.Items[0].Command[0] | Should -Be '/add-driver'
        @($plan.Items[0].Command).Count | Should -Be 2
        Add-Content $plan.Items[0].Command[1] 'x'
        (New-WdtRestorePlan -Context $context -BackupId $backup.Id).Code | Should -Be 8
        (Invoke-WdtPlan -Context $context -Plan $plan -PlanId $plan.Id -Acknowledge $plan.Items[0].Target).Success | Should -BeFalse
        Get-ChangeCall $system | Should -BeNullOrEmpty
    }
    It 'stops with 9 when any file of the package changed after the preview' {
        $file = Join-Path $source 'demo.inf'
        Set-Content (Join-Path $source 'demo.sys') 'one'
        $plan = (New-WdtInstallPlan -Context $context -Path $file).Data[0]
        Set-Content (Join-Path $source 'demo.sys') 'two'
        (Invoke-WdtPlan -Context $context -Plan $plan -PlanId $plan.Id -Acknowledge $file).Code | Should -Be 9
        Get-ChangeCall $system | Should -BeNullOrEmpty
    }
    It 'keeps the package files locked against changes while Windows reads them' {
        $file = Join-Path $source 'demo.inf'
        $plan = (New-WdtInstallPlan -Context $context -Path $file).Data[0]
        $seen = @{}
        $system.OnAdd = { try { Add-Content -LiteralPath $file 'x' -ErrorAction Stop; $seen.changed = $true } catch { $seen.changed = $false } }.GetNewClosure()
        (Invoke-WdtPlan -Context $context -Plan $plan -PlanId $plan.Id -Acknowledge $file).Code | Should -Be 0
        $seen.changed | Should -BeFalse
        { Add-Content -LiteralPath $file 'x' -ErrorAction Stop } | Should -Not -Throw
    }
    It 'refuses a package folder that contains a link to another folder' {
        $outside = Join-Path $root 'outside'
        [void](New-Item -ItemType Directory -Force $outside)
        [void](New-Item -ItemType Junction -Path (Join-Path $source 'link') -Target $outside)
        (New-WdtInstallPlan -Context $context -Path (Join-Path $source 'demo.inf')).Code | Should -Be 5
    }
    It 'rejects a backup whose package folder points outside the backup' {
        $backup = (New-WdtBackup -Context $context -PublishedName 'oem1.inf').Data[0]
        $manifest = Join-Path $backup.Path 'manifest.json'
        $data = Get-Content $manifest -Raw | ConvertFrom-Json
        $data.packages[0].folder = '..\..\src'
        ConvertTo-Json $data -Depth 8 | Set-Content $manifest -Encoding UTF8
        (New-WdtRestorePlan -Context $context -BackupId $backup.Id).Code | Should -Be 8
    }
    It 'asks for confirmation when ordinary users could have written the backup' {
        $backup = (New-WdtBackup -Context $context -PublishedName 'oem1.inf').Data[0]
        $plan = (New-WdtRestorePlan -Context $context -BackupId $backup.Id).Data[0]
        $plan.Items[0].Risk | Should -Be 'CAUTION'
    }
    It 'gives a different plan ID when only the risk differs' {
        $backup = (New-WdtBackup -Context $context -PublishedName 'oem1.inf').Data[0]
        # Pester mocks miss when the module was imported more than once, so stand in inside the one in use.
        $engine = (Get-Command New-WdtRestorePlan).ScriptBlock.Module
        # A signed driver, so that only the trust in the backup folder decides the risk.
        & $engine { function script:Get-WdtInfInfo($Path) { [pscustomobject]@{ Path = $Path; Name = 'a.inf'; Provider = 'p'; Version = '1.0'; CatalogPath = $null; Signature = 'Valid' } } }
        try {
            $first = (New-WdtRestorePlan -Context $context -BackupId $backup.Id).Data[0]
            & $engine { function script:Test-WdtTrustedPath($Path) { $true } }
            $second = (New-WdtRestorePlan -Context $context -BackupId $backup.Id).Data[0]
            $run = Invoke-WdtPlan -Context $context -Plan $second -PlanId $second.Id
        } finally {
            & $engine { Remove-Item function:Get-WdtInfInfo, function:Test-WdtTrustedPath -ErrorAction SilentlyContinue }
        }
        $first.Items[0].Risk | Should -Be 'CAUTION'
        $second.Items[0].Risk | Should -Be 'SAFE'
        $run.Code | Should -Be 0 -Because $run.Message
        $second.Id | Should -Not -Be $first.Id
    }
    It 'refuses a backup ID that is a path' {
        (New-WdtRestorePlan -Context $context -BackupId '..\..\x').Code | Should -Be 2
    }
}

Describe 'Changing tool commands' {
    It 'still refuses with -AllowChange: <line>' -ForEach @(
        @{ line = '/delete-driver oem1.inf /force' }
        @{ line = '/delete-driver oem1.inf /uninstall' }
        @{ line = '/delete-driver *' }
        @{ line = '/delete-driver C:\x.inf' }
        @{ line = '/add-driver C:\d\*.inf /subdirs' }
        @{ line = '/add-driver relative.inf' }
        @{ line = '/remove-device X' }
    ) {
        $calls = @{ n = 0 }
        { Invoke-WdtTool -Name pnputil -Arguments ($line -split ' ') -AllowChange -Runner { $calls.n++ } } | Should -Throw '*not allowed*'
        $calls.n | Should -Be 0
    }
    It 'will not really delete while tests run' {
        # Set here too, so a run without Invoke-Tests.ps1 cannot reach the real driver store.
        $before = $env:WDT_BLOCK_SYSTEM_CHANGES
        $env:WDT_BLOCK_SYSTEM_CHANGES = '1'
        try {
            { Invoke-WdtTool -Name pnputil -Arguments '/delete-driver', 'oem99999.inf' -AllowChange } | Should -Throw '*blocked*'
        } finally { $env:WDT_BLOCK_SYSTEM_CHANGES = $before }
    }
}

Describe 'Folder permissions' {
    It 'detects and removes standard user write access' {
        $folder = Join-Path $TestDrive 'acl'
        [void](New-Item -ItemType Directory $folder)
        $acl = [IO.Directory]::GetAccessControl($folder)
        $users = New-Object Security.Principal.SecurityIdentifier 'S-1-5-32-545'
        $acl.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule($users, 'Modify', 'ContainerInherit,ObjectInherit', 'None', 'Allow')))
        [IO.Directory]::SetAccessControl($folder, $acl)
        Test-WdtUserWritable -Path $folder | Should -BeTrue
        $secured = Get-WdtAdminOnlySecurity
        $rules = $secured.GetAccessRules($true, $false, [Security.Principal.SecurityIdentifier])
        ($rules | Where-Object { $_.IdentityReference.Value -eq 'S-1-5-32-545' }).FileSystemRights | Should -Match 'ReadAndExecute'
        ($rules | Where-Object { $_.IdentityReference.Value -eq 'S-1-5-32-545' }).FileSystemRights | Should -Not -Match 'Write|Modify|FullControl'
        $secured.AreAccessRulesProtected | Should -BeTrue
    }
}
