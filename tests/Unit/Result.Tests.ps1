BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\..\src\WDT\WDT.psd1') -Force
}

Describe 'New-WdtResult' {
    It 'is a success with code 0 by default' {
        $r = New-WdtResult
        $r.Success | Should -BeTrue
        $r.Code | Should -Be 0
        $r.RebootRequired | Should -BeFalse
    }
    It 'treats 3010 as success that needs a reboot' {
        $r = New-WdtResult -Code 3010
        $r.Success | Should -BeTrue
        $r.RebootRequired | Should -BeTrue
    }
    It 'treats any other code as failure' {
        (New-WdtResult -Code 5).Success | Should -BeFalse
    }
    It 'always returns Data as an array' {
        $empty = New-WdtResult
        $one = New-WdtResult -Data 'x'
        , $empty.Data | Should -BeOfType [object[]]
        $empty.Data.Count | Should -Be 0
        , $one.Data | Should -BeOfType [object[]]
        $one.Data.Count | Should -Be 1
    }
}
