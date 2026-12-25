BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\..\src\WDT\WDT.psd1') -Force
}

Describe 'Invoke-WdtTool without -AllowChange refuses anything but read-only queries' {
    It 'never starts the tool for: <line>' -ForEach @(
        @{ line = '/delete-driver oem1.inf' }
        @{ line = '/delete-driver oem1.inf /force' }
        @{ line = '/add-driver x.inf /install' }
        @{ line = '/remove-device ROOT\X' }
        @{ line = '/enum-drivers /delete-driver oem1.inf' }
        @{ line = '/enum-drivers /output-file C:\x.xml' }
        @{ line = '/scan-devices' }
        @{ line = 'xml /enum-drivers' }
    ) {
        $calls = @{ count = 0 }
        $runner = { $calls.count++ }
        { Invoke-WdtTool -Name pnputil -Arguments ($line -split ' ') -Runner $runner } | Should -Throw '*not allowed*'
        $calls.count | Should -Be 0
    }
    It 'refuses a tool that is not on the list' {
        { Invoke-WdtTool -Name cmd -Arguments '/enum-drivers' } | Should -Throw '*pnputil*'
    }
}
