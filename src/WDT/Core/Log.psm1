Set-StrictMode -Version 2.0

function Write-WdtLog {
    <# Appends one JSON event to the day's log. Throws if it cannot, so callers can stop. #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Directory,
        [Parameter(Mandatory = $true)][ValidateSet('Debug', 'Info', 'Warning', 'Error')][string]$Level,
        [Parameter(Mandatory = $true)][string]$Module,
        [Parameter(Mandatory = $true)][string]$Event,
        [string]$Message = '',
        [string]$OperationId = '',
        [string]$Target = '',
        [string]$Command = '',
        [Nullable[int]]$ExitCode,
        [Nullable[long]]$DurationMs
    )
    $now = [DateTime]::UtcNow
    $culture = [Globalization.CultureInfo]::InvariantCulture
    $entry = [ordered]@{
        time        = $now.ToString("yyyy-MM-dd'T'HH:mm:ss.fff'Z'", $culture)
        level       = $Level
        operationId = $OperationId
        module      = $Module
        event       = $Event
        target      = $Target
        command     = $Command
        exitCode    = $ExitCode
        durationMs  = $DurationMs
        message     = $Message
    }
    $line = (ConvertTo-Json -InputObject $entry -Compress) + [Environment]::NewLine
    try {
        [void][IO.Directory]::CreateDirectory($Directory)
        $path = Join-Path $Directory ('wdt-{0}.jsonl' -f $now.ToString('yyyyMMdd', $culture))
        [IO.File]::AppendAllText($path, $line, (New-Object Text.UTF8Encoding($false)))
    } catch {
        throw "Audit log could not be written to '$Directory': $($_.Exception.Message)"
    }
}

function Remove-WdtOldLog {
    <# Deletes daily logs older than the retention period. The date comes from the file name. #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Directory, [Parameter(Mandatory = $true)][int]$RetentionDays)
    if (-not (Test-Path -LiteralPath $Directory)) { return }
    $limit = 'wdt-{0}' -f [DateTime]::UtcNow.AddDays(-$RetentionDays).ToString('yyyyMMdd', [Globalization.CultureInfo]::InvariantCulture)
    Get-ChildItem -LiteralPath $Directory -File |
        Where-Object { $_.Name -match '^wdt-\d{8}\.jsonl$' -and [string]::CompareOrdinal($_.BaseName, $limit) -lt 0 } |
        ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue }
}
