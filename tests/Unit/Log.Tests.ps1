BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\..\src\WDT\WDT.psd1') -Force
}

Describe 'Write-WdtLog' {
    BeforeEach {
        $dir = Join-Path $TestDrive ([guid]::NewGuid().ToString())
    }
    It 'creates the folder and appends one JSON object per line' {
        Write-WdtLog -Directory $dir -Level Info -Module Test -Event Start -Message "first`nline"
        Write-WdtLog -Directory $dir -Level Error -Module Test -Event End -Message 'second' -ExitCode 5 -Target 'oem1.inf'
        $file = @(Get-ChildItem -LiteralPath $dir -Filter 'wdt-*.jsonl')
        $file.Count | Should -Be 1
        $file[0].Name | Should -Match '^wdt-\d{8}\.jsonl$'
        $lines = @(Get-Content -LiteralPath $file[0].FullName -Encoding UTF8)
        $lines.Count | Should -Be 2
        $first = $lines[0] | ConvertFrom-Json
        $first.message | Should -Be "first`nline"
        $first.level | Should -Be 'Info'
        $lines[0] | Should -Match '"time":"\d{4}-\d{2}-\d{2}T[0-9:.]+Z"'
        $second = $lines[1] | ConvertFrom-Json
        $second.exitCode | Should -Be 5
        $second.target | Should -Be 'oem1.inf'
    }
    It 'keeps non-ASCII text' {
        $name = "Realtek$([char]0x00AE) $([char]0x09A1)"
        Write-WdtLog -Directory $dir -Level Info -Module Test -Event Name -Message $name
        $line = Get-Content -LiteralPath (Get-ChildItem -LiteralPath $dir).FullName -Encoding UTF8
        ($line | ConvertFrom-Json).message | Should -Be $name
    }
    It 'throws when the log cannot be written' {
        $blocker = Join-Path $TestDrive 'a-file'
        Set-Content -LiteralPath $blocker -Value 'x'
        { Write-WdtLog -Directory (Join-Path $blocker 'logs') -Level Info -Module T -Event E -Message m } | Should -Throw '*Audit log*a-file*'
    }
}
