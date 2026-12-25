BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\..\src\WDT\WDT.psd1') -Force
    $script:defaults = Join-Path $PSScriptRoot '..\..\config\defaults.json'
}

Describe 'Machine settings trust' {
    It 'trusts a folder owned by Windows' {
        Test-WdtTrustedPath -Path $env:SystemRoot | Should -BeTrue
    }
    It 'does not trust a file an ordinary user owns' -Skip:([Security.Principal.WindowsIdentity]::GetCurrent().Owner.Value -eq 'S-1-5-32-544') {
        $file = Join-Path $TestDrive 'settings.json'
        Set-Content $file '{}'
        Test-WdtTrustedPath -Path $file | Should -BeFalse
    }
    It 'ignores untrusted machine settings when elevated' -Skip:([Security.Principal.WindowsIdentity]::GetCurrent().Owner.Value -eq 'S-1-5-32-544') {
        $machine = Join-Path $TestDrive 'machine.json'
        Set-Content $machine '{"backupRoot":"X:\\planted"}'
        (Get-WdtConfig -DefaultsPath $defaults -MachinePath $machine -Elevated $true).backupRoot | Should -Not -Be 'X:\planted'
    }
}

Describe 'Who can write' {
    It 'counts one named user, not only the Users group' {
        $folder = Join-Path $TestDrive 'named'
        New-Item -ItemType Directory $folder | Out-Null
        $acl = New-Object Security.AccessControl.DirectorySecurity
        $acl.SetAccessRuleProtection($true, $false)
        $me = [Security.Principal.WindowsIdentity]::GetCurrent().User
        $acl.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule($me, 'Modify', 'Allow')))
        [IO.Directory]::SetAccessControl($folder, $acl)
        Test-WdtUserWritable -Path $folder | Should -BeTrue
    }
    It 'does not flag a Windows folder' { Test-WdtUserWritable -Path $env:SystemRoot | Should -BeFalse }
}

Describe 'Machine data folder' {
    BeforeEach {
        $root = Join-Path $TestDrive ([guid]::NewGuid())
        $machine = Join-Path $root 'WinDriverToolkit'
        [void](New-Item -ItemType Directory -Force (Join-Path $machine 'Logs'))
        Set-Content (Join-Path $machine 'Logs\planted.txt') 'x'
        # Unelevated tests cannot give a folder to Administrators, so use the current user.
        $security = New-Object Security.AccessControl.DirectorySecurity
        $security.SetAccessRuleProtection($true, $false)
        $me = [Security.Principal.WindowsIdentity]::GetCurrent().User
        $security.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule($me, 'FullControl', 'ContainerInherit,ObjectInherit', 'None', 'Allow')))
    }
    It 'moves a folder that someone else prepared out of the way' {
        Mock -ModuleName Security Test-WdtTrustedPath { -not (Test-Path (Join-Path $Path 'Logs')) }
        Initialize-WdtDataFolder -Path (Join-Path $machine 'Logs') -Elevated $true -MachineRoot $machine -Security $security
        Join-Path $machine 'Logs\planted.txt' | Should -Not -Exist
        Join-Path $machine 'Logs' | Should -Exist
        @(Get-ChildItem $root -Filter 'WinDriverToolkit.untrusted-*').Count | Should -Be 1
    }
    It 'keeps a trusted folder and its contents' {
        Mock -ModuleName Security Test-WdtTrustedPath { $true }
        Initialize-WdtDataFolder -Path (Join-Path $machine 'Logs') -Elevated $true -MachineRoot $machine -Security $security
        Join-Path $machine 'Logs\planted.txt' | Should -Exist
    }
    It 'stops when the new folder still cannot be trusted' {
        Mock -ModuleName Security Test-WdtTrustedPath { $false }
        { Initialize-WdtDataFolder -Path $machine -Elevated $true -MachineRoot $machine -Security $security } | Should -Throw '*trust*'
    }
}

Describe 'Remove-WdtOldLog' {
    It 'deletes only toolkit logs older than the retention period' {
        $logs = Join-Path $TestDrive 'Logs'
        New-Item -ItemType Directory $logs | Out-Null
        $old = 'wdt-{0}.jsonl' -f [DateTime]::UtcNow.AddDays(-91).ToString('yyyyMMdd')
        $new = 'wdt-{0}.jsonl' -f [DateTime]::UtcNow.AddDays(-1).ToString('yyyyMMdd')
        foreach ($n in $old, $new, 'notes.txt', 'wdt-bad.jsonl') { Set-Content (Join-Path $logs $n) 'x' }
        Remove-WdtOldLog -Directory $logs -RetentionDays 90
        Join-Path $logs $old | Should -Not -Exist
        foreach ($n in $new, 'notes.txt', 'wdt-bad.jsonl') { Join-Path $logs $n | Should -Exist }
    }
}
