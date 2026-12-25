BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\..\src\WDT\WDT.psd1') -Force
    Add-Type -Namespace WdtTest -Name Shell -MemberDefinition @'
[DllImport("shell32.dll", SetLastError = true)]
public static extern IntPtr CommandLineToArgvW([MarshalAs(UnmanagedType.LPWStr)] string lpCmdLine, out int pNumArgs);
[DllImport("kernel32.dll")]
public static extern IntPtr LocalFree(IntPtr hMem);
'@
    function Split-CommandLine([string]$line) {
        $count = 0
        $ptr = [WdtTest.Shell]::CommandLineToArgvW("tool.exe $line", [ref]$count)
        try {
            for ($i = 1; $i -lt $count; $i++) {
                $item = [Runtime.InteropServices.Marshal]::ReadIntPtr($ptr, $i * [IntPtr]::Size)
                [Runtime.InteropServices.Marshal]::PtrToStringUni($item)
            }
        } finally { [void][WdtTest.Shell]::LocalFree($ptr) }
    }
}

Describe 'ConvertTo-WdtArgumentString' {
    It 'delivers the argument unchanged: <value>' -ForEach @(
        @{ value = '/enum-drivers' }
        @{ value = 'C:\Program Files\x.inf' }
        @{ value = 'C:\dir with space\' }
        @{ value = 'say "hi"' }
        @{ value = 'back\\slash"quote' }
        @{ value = '' }
        @{ value = 'a&b|c' }
    ) {
        $back = @(Split-CommandLine (ConvertTo-WdtArgumentString -Arguments @($value, 'end')))
        $back.Count | Should -Be 2
        $back[0] | Should -BeExactly $value
    }
}

Describe 'ConvertFrom-WdtToolBytes' {
    It 'decodes UTF-8' {
        $text = "Intel$([char]0x00AE) $([char]0x09A1)"
        ConvertFrom-WdtToolBytes -Bytes ([Text.Encoding]::UTF8.GetBytes($text)) | Should -BeExactly $text
    }
    It 'drops a UTF-8 byte order mark' {
        ConvertFrom-WdtToolBytes -Bytes ([byte[]](0xEF, 0xBB, 0xBF, 0x41)) | Should -BeExactly 'A'
    }
    It 'falls back to the OEM code page for bytes that are not UTF-8' {
        $oem = [Text.Encoding]::GetEncoding([Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage)
        $bytes = [byte[]](0x41, 0x82, 0x42)
        ConvertFrom-WdtToolBytes -Bytes $bytes | Should -BeExactly $oem.GetString($bytes)
    }
    It 'returns an empty string for no output' {
        ConvertFrom-WdtToolBytes -Bytes ([byte[]]@()) | Should -BeExactly ''
    }
}

Describe 'Invoke-WdtTool' {
    It 'runs the tool from System32 and reports the outcome' {
        $seen = @{}
        $runner = { param($path, $arguments) $seen.path = $path; $seen.args = $arguments; [pscustomobject]@{ ExitCode = 259; Output = 'none' } }
        $r = Invoke-WdtTool -Name pnputil -Arguments '/enum-drivers' -Runner $runner
        $seen.path | Should -Be (Join-Path ([Environment]::SystemDirectory) 'pnputil.exe')
        @($seen.args) | Should -Be @('/enum-drivers')
        $r.ExitCode | Should -Be 259
        $r.Output | Should -Be 'none'
        $r.DurationMs | Should -BeGreaterOrEqual 0
    }
    It 'reads real package data from this computer' {
        $r = Invoke-WdtTool -Name pnputil -Arguments '/enum-drivers'
        $r.ExitCode | Should -Be 0
        $r.Output | Should -BeLike '*.inf*'
    }
}

Describe 'Get-WdtCapability' {
    It 'reports both XML queries as available when they return PnPUtil XML' {
        $c = Get-WdtCapability -Runner { [pscustomobject]@{ ExitCode = 0; Output = '<?xml version="1.0" encoding="utf-8"?><PnpUtil Version="x"></PnpUtil>' } }
        $c.DriverXml | Should -BeTrue
        $c.DeviceXml | Should -BeTrue
    }
    It 'reports unavailable when the switch is rejected' {
        $c = Get-WdtCapability -Runner { [pscustomobject]@{ ExitCode = 87; Output = 'Invalid' } }
        $c.DriverXml | Should -BeFalse
        $c.DeviceXml | Should -BeFalse
    }
    It 'reports unavailable when the output is not the expected XML: <output>' -ForEach @(
        @{ output = 'Microsoft PnP Utility' }
        @{ output = '<Other/>' }
        @{ output = '' }
    ) {
        $runner = { [pscustomobject]@{ ExitCode = 0; Output = $output } }.GetNewClosure()
        (Get-WdtCapability -Runner $runner).DriverXml | Should -BeFalse
    }
}
