BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\..\src\WDT\WDT.psd1') -Force
    $script:shipped = Join-Path $PSScriptRoot '..\..\config\defaults.json'
    function Set-Json($name, $text) {
        $path = Join-Path $TestDrive $name
        Set-Content -LiteralPath $path -Value $text -Encoding UTF8
        $path
    }
}

Describe 'Get-WdtConfig' {
    BeforeEach {
        $defaults = Set-Json 'defaults.json' '{"schemaVersion":1,"backupRoot":"%ProgramData%\\WDT\\Backups","logRetentionDays":90,"theme":"System","redactSerials":false}'
    }
    It 'loads the shipped defaults file' {
        $c = Get-WdtConfig -DefaultsPath $script:shipped
        $c.schemaVersion | Should -Be 1
        $c.theme | Should -Be 'System'
        $c.logRetentionDays | Should -Be 90
        $c.redactSerials | Should -BeFalse
    }
    It 'ships comfortable rows and an expanded sidebar' {
        $c = Get-WdtConfig -DefaultsPath $script:shipped
        $c.density | Should -Be 'Comfortable'
        $c.sidebar | Should -Be 'Expanded'
    }
    It 'rejects an unknown density' {
        $user = Set-Json 'user.json' '{"density":"Tiny"}'
        { Get-WdtConfig -DefaultsPath $defaults -UserPath $user } | Should -Throw '*density*'
    }
    It 'takes only appearance settings from the user file when elevated' {
        $user = Set-Json 'user.json' '{"theme":"Light","logRetentionDays":1,"backupRoot":"X:\\mine"}'
        $c = Get-WdtConfig -DefaultsPath $defaults -UserPath $user -Elevated $true
        $c.theme | Should -Be 'Light'
        $c.logRetentionDays | Should -Be 90
        $c.backupRoot | Should -Not -Be 'X:\mine'
    }
    It 'rejects an unreasonably long log retention' {
        $user = Set-Json 'user.json' '{"logRetentionDays":100000}'
        { Get-WdtConfig -DefaultsPath $defaults -UserPath $user } | Should -Throw '*logRetentionDays*'
    }
    It 'does not let an environment variable move the machine folder when elevated' {
        $before = $env:ProgramData
        $env:ProgramData = 'X:\planted'
        try { (Get-WdtConfig -DefaultsPath $defaults -Elevated $true).backupRoot | Should -Not -BeLike 'X:\*' }
        finally { $env:ProgramData = $before }
    }
    It 'refuses any other environment variable in backupRoot when elevated' {
        $odd = Set-Json 'odd.json' '{"schemaVersion":1,"backupRoot":"%TEMP%\\Backups","logRetentionDays":90,"theme":"System","redactSerials":false}'
        { Get-WdtConfig -DefaultsPath $odd -Elevated $true } | Should -Throw '*full path*'
    }
    It 'expands environment variables in backupRoot' {
        (Get-WdtConfig -DefaultsPath $defaults).backupRoot | Should -Be (Join-Path $env:ProgramData 'WDT\Backups')
    }
    It 'lets machine then user settings override' {
        $machine = Set-Json 'machine.json' '{"theme":"Dark","logRetentionDays":30}'
        $user = Set-Json 'user.json' '{"theme":"Light"}'
        $c = Get-WdtConfig -DefaultsPath $defaults -MachinePath $machine -UserPath $user
        $c.theme | Should -Be 'Light'
        $c.logRetentionDays | Should -Be 30
    }
    It 'ignores optional files that do not exist' {
        $c = Get-WdtConfig -DefaultsPath $defaults -UserPath (Join-Path $TestDrive 'none.json')
        $c.theme | Should -Be 'System'
    }
    It 'uses the user backupRoot when not elevated' {
        $user = Set-Json 'user.json' '{"backupRoot":"X:\\mine"}'
        (Get-WdtConfig -DefaultsPath $defaults -UserPath $user -Elevated $false).backupRoot | Should -Be 'X:\mine'
    }
    It 'ignores the user backupRoot when elevated' {
        $user = Set-Json 'user.json' '{"backupRoot":"X:\\mine","theme":"Dark"}'
        $c = Get-WdtConfig -DefaultsPath $defaults -UserPath $user -Elevated $true
        $c.backupRoot | Should -Be (Join-Path $env:ProgramData 'WDT\Backups')
        $c.theme | Should -Be 'Dark'
    }
    It 'throws and names the file when JSON is broken' {
        $bad = Set-Json 'broken.json' '{ nope'
        { Get-WdtConfig -DefaultsPath $defaults -UserPath $bad } | Should -Throw '*broken.json*'
    }
    It 'throws when a value has the wrong type: <name>' -ForEach @(
        @{ name = 'logRetentionDays'; json = '{"logRetentionDays":"many"}' }
        @{ name = 'redactSerials'; json = '{"redactSerials":"yes"}' }
        @{ name = 'theme'; json = '{"theme":"Purple"}' }
        @{ name = 'backupRoot'; json = '{"backupRoot":""}' }
    ) {
        $bad = Set-Json 'typed.json' $json
        { Get-WdtConfig -DefaultsPath $defaults -UserPath $bad } | Should -Throw "*typed.json*$name*"
    }
    It 'throws when the defaults file is missing' {
        { Get-WdtConfig -DefaultsPath (Join-Path $TestDrive 'gone.json') } | Should -Throw '*gone.json*'
    }
}
