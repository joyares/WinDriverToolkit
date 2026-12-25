# The only module that starts external driver tools.
Set-StrictMode -Version 2.0

# Queries run freely; anything that writes needs -AllowChange and an exact command shape.
$script:QueryCommands = @('/enum-drivers', '/enum-devices')
$script:QueryOptions = @('/devices', '/drivers', '/deviceids', '/files', '/services', '/relations', '/format', 'xml')

function ConvertTo-WdtArgumentString {
    <# Quotes arguments by the rules of CommandLineToArgvW. #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string[]]$Arguments)
    $quoted = foreach ($argument in $Arguments) {
        if ($argument.Length -gt 0 -and $argument -notmatch '[\s"]') { $argument; continue }
        # Double the backslashes before a quote, and those before the closing quote.
        $escaped = $argument -replace '(\\*)"', '$1$1\"'
        $escaped = $escaped -replace '(\\+)$', '$1$1'
        '"' + $escaped + '"'
    }
    $quoted -join ' '
}

function ConvertFrom-WdtToolBytes {
    <# Strict UTF-8 first, then the OEM code page used by console tools. #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][byte[]]$Bytes)
    if ($Bytes.Length -eq 0) { return '' }
    $start = 0
    if ($Bytes.Length -ge 3 -and $Bytes[0] -eq 0xEF -and $Bytes[1] -eq 0xBB -and $Bytes[2] -eq 0xBF) { $start = 3 }
    try {
        (New-Object Text.UTF8Encoding($false, $true)).GetString($Bytes, $start, $Bytes.Length - $start)
    } catch [Text.DecoderFallbackException] {
        $codePage = [Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage
        [Text.Encoding]::GetEncoding($codePage).GetString($Bytes)
    }
}

function Start-WdtProcess {
    param([string]$Path, [string[]]$Arguments)
    $info = New-Object Diagnostics.ProcessStartInfo
    $info.FileName = $Path
    $info.Arguments = ConvertTo-WdtArgumentString -Arguments $Arguments
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $process = [Diagnostics.Process]::Start($info)
    try {
        $buffer = New-Object IO.MemoryStream
        $process.StandardOutput.BaseStream.CopyTo($buffer)
        $process.WaitForExit()
        [pscustomobject]@{ ExitCode = $process.ExitCode; Output = (ConvertFrom-WdtToolBytes -Bytes $buffer.ToArray()) }
    } finally {
        $process.Dispose()
    }
}

function Test-WdtToolArgument {
    # Every accepted command shape is listed here. /force, /uninstall and wildcards never match.
    param([string]$Name, [string[]]$Arguments, [bool]$AllowChange)
    $verb = $Arguments[0]
    $count = $Arguments.Count
    $published = '^oem\d+\.inf$'
    if ($Name -eq 'pnputil') {
        if ($script:QueryCommands -contains $verb) {
            foreach ($option in ($Arguments | Select-Object -Skip 1)) {
                if ($script:QueryOptions -notcontains $option) { return $false }
            }
            return $true
        }
        if (-not $AllowChange) { return $false }
        if ($verb -eq '/export-driver') { return ($count -eq 3 -and $Arguments[1] -match $published -and (Test-WdtFullPath $Arguments[2])) }
        if ($verb -eq '/delete-driver') { return ($count -eq 2 -and $Arguments[1] -match $published) }
        if ($verb -eq '/add-driver') {
            if ($count -lt 2 -or $count -gt 3 -or ($count -eq 3 -and $Arguments[2] -ne '/install')) { return $false }
            return ((Test-WdtFullPath $Arguments[1]) -and $Arguments[1] -like '*.inf' -and $Arguments[1] -notmatch '[*?]')
        }
        return $false
    }
    return ($AllowChange -and $count -eq 3 -and $verb -eq '/online' -and $Arguments[1] -eq '/export-driver' -and
        $Arguments[2] -like '/destination:*' -and (Test-WdtFullPath $Arguments[2].Substring(13)))
}

function Test-WdtFullPath {
    param([string]$Path)
    $Path -match '^([A-Za-z]:\\|\\\\)'
}

function Invoke-WdtTool {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][ValidateSet('pnputil', 'dism')][string]$Name,
        [Parameter(Mandatory = $true)][string[]]$Arguments,
        [scriptblock]$Runner,
        [switch]$AllowChange
    )
    if (-not (Test-WdtToolArgument -Name $Name -Arguments $Arguments -AllowChange $AllowChange.IsPresent)) {
        throw "Arguments are not allowed: $($Arguments -join ' ')"
    }

    $path = Join-Path ([Environment]::SystemDirectory) "$Name.exe"
    $timer = [Diagnostics.Stopwatch]::StartNew()
    if ($Runner) { $run = & $Runner $path $Arguments }
    else {
        if ($env:WDT_BLOCK_SYSTEM_CHANGES -eq '1' -and @('/add-driver', '/delete-driver') -contains $Arguments[0]) {
            throw 'System changes are blocked in this process (WDT_BLOCK_SYSTEM_CHANGES).'
        }
        $run = Start-WdtProcess -Path $path -Arguments $Arguments
    }
    [pscustomobject]@{
        Path       = $path
        Arguments  = $Arguments
        ExitCode   = $run.ExitCode
        Output     = $run.Output
        DurationMs = $timer.ElapsedMilliseconds
    }
}

function Test-WdtXmlQuery {
    param([string[]]$Arguments, [scriptblock]$Runner)
    $result = Invoke-WdtTool -Name pnputil -Arguments $Arguments -Runner $Runner
    if ($result.ExitCode -ne 0) { return $false }
    try { $xml = [xml]$result.Output } catch { return $false }
    $null -ne $xml -and $null -ne $xml.DocumentElement -and $xml.DocumentElement.Name -eq 'PnpUtil'
}

function Get-WdtCapability {
    <# Which PnPUtil XML queries work on this Windows build (they are not all documented). #>
    [CmdletBinding()]
    param([scriptblock]$Runner)
    [pscustomobject]@{
        DriverXml = Test-WdtXmlQuery -Arguments '/enum-drivers', '/devices', '/format', 'xml' -Runner $Runner
        DeviceXml = Test-WdtXmlQuery -Arguments '/enum-devices', '/deviceids', '/drivers', '/format', 'xml' -Runner $Runner
    }
}
