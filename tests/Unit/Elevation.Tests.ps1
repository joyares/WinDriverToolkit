BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\..\src\WDT\WDT.psd1') -Force
}

Describe 'Elevation' {
    It 'reports the same answer as Windows' {
        $expected = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
        Test-WdtElevated | Should -Be $expected
    }
    It 'refuses a privileged operation without elevation' {
        $r = Assert-WdtElevated -Operation 'restore' -Elevated $false
        $r.Success | Should -BeFalse
        $r.Code | Should -Be 3
        $r.Message | Should -BeLike '*restore*administrator*'
    }
    It 'allows a privileged operation when elevated' {
        (Assert-WdtElevated -Operation 'restore' -Elevated $true).Code | Should -Be 0
    }
    It 'keeps elevated data in ProgramData' {
        Get-WdtDataRoot -Elevated $true | Should -Be (Join-Path ([Environment]::GetFolderPath('CommonApplicationData')) 'WinDriverToolkit')
    }
    It 'keeps unelevated data in LocalAppData' {
        Get-WdtDataRoot -Elevated $false | Should -Be (Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'WinDriverToolkit')
    }
}
