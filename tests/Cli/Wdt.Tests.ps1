BeforeAll {
    $script:cli = Join-Path $PSScriptRoot '..\..\wdt.ps1'
    function Invoke-Cli([string[]]$Arguments) {
        $all = & powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $script:cli @Arguments 2>&1
        $code = $LASTEXITCODE
        [pscustomobject]@{
            Code   = $code
            StdOut = (@($all | Where-Object { $_ -isnot [Management.Automation.ErrorRecord] }) -join "`n")
            StdErr = (@($all | Where-Object { $_ -is [Management.Automation.ErrorRecord] }) -join "`n")
        }
    }
}

Describe 'wdt.ps1 help' {
    It 'lists every command: <line>' -ForEach @(
        @{ line = '' }
        @{ line = 'help' }
        @{ line = '-Help' }
    ) {
        $r = Invoke-Cli @($line -split ' ' | Where-Object { $_ })
        $r.Code | Should -Be 0
        foreach ($name in 'inventory', 'usb', 'other', 'backup', 'restore', 'install', 'cleanup', 'health', 'report') {
            $r.StdOut | Should -Match "(?m)^\s+$name\b"
        }
    }
    It 'shows help for one command' {
        $r = Invoke-Cli 'backup', '-Help'
        $r.Code | Should -Be 0
        $r.StdOut | Should -BeLike '*wdt.ps1 backup*create*list*verify*'
    }
}

Describe 'wdt.ps1 usage errors' {
    It 'exits 2 for: <line>' -ForEach @(
        @{ line = 'destroy' }
        @{ line = 'inventory -Force' }
        @{ line = 'inventory extra' }
        @{ line = 'backup erase' }
        @{ line = 'backup' }
        @{ line = 'backup create' }
        @{ line = 'backup verify' }
        @{ line = 'restore' }
        @{ line = 'install' }
        @{ line = 'report -Type Nope' }
        @{ line = 'cleanup -Package' }
    ) {
        $r = Invoke-Cli ($line -split ' ')
        $r.Code | Should -Be 2
        $r.StdErr | Should -Not -BeNullOrEmpty
        $r.StdOut | Should -BeNullOrEmpty
    }
    It 'still returns JSON for a usage error' {
        $r = Invoke-Cli 'inventory', '-Bogus', '-Json'
        $r.Code | Should -Be 2
        $o = $r.StdOut | ConvertFrom-Json
        $o.success | Should -BeFalse
        $o.code | Should -Be 2
        $o.message | Should -BeLike '*-Bogus*'
    }
}

Describe 'wdt.ps1 read-only commands on this computer' {
    It 'returns inventory as one JSON object' {
        $r = Invoke-Cli 'inventory', '-Json'
        $r.Code | Should -Be 0
        $o = $r.StdOut | ConvertFrom-Json
        $o.success | Should -BeTrue
        @($o.data).Count | Should -BeGreaterThan 0
        $o.data[0].PSObject.Properties.Name | Should -Contain 'InstanceId'
    }
    It 'filters: <line>' -ForEach @(@{ line = 'usb' }, @{ line = 'other -Category Network' }, @{ line = 'inventory -Problem' }, @{ line = 'health' }, @{ line = 'cleanup' }, @{ line = 'backup list' }) {
        $r = Invoke-Cli (($line -split ' ') + '-Json')
        $r.Code | Should -Be 0
        ($r.StdOut | ConvertFrom-Json).code | Should -Be 0
    }
    It 'writes a report where asked' {
        $out = Join-Path $TestDrive 'reports'
        $r = Invoke-Cli 'report', '-Type', 'Health', '-Format', 'Json', '-OutPath', $out
        $r.Code | Should -Be 0
        @(Get-ChildItem $out -Filter *.json).Count | Should -Be 1
    }
}

Describe 'wdt.ps1 change commands stay safe' {
    It 'returns 4 for an unknown package' {
        (Invoke-Cli 'cleanup', '-Package', 'oem99999.inf').Code | Should -Be 4
    }
    It 'returns 4 when there is no INF to install' {
        (Invoke-Cli 'install', '-Path', (Join-Path $TestDrive 'none')).Code | Should -Be 4
    }
    It 'previews an install without running it, then needs administrator to run' {
        $inf = Join-Path $TestDrive 'demo.inf'
        Set-Content $inf "[Version]`r`nClass=USBDevice"
        $preview = Invoke-Cli 'install', '-Path', $inf, '-Json'
        $preview.Code | Should -Be 0
        $plan = ($preview.StdOut | ConvertFrom-Json).data[0]
        $plan.id | Should -Match '^[0-9a-f]{16}$'
        $admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
        if (-not $admin) {
            (Invoke-Cli 'install', '-Path', $inf, '-PlanId', $plan.id, '-Acknowledge', $inf).Code | Should -Be 3
        }
    }
}
