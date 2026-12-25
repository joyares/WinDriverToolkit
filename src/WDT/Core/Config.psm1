Set-StrictMode -Version 2.0
Import-Module (Join-Path $PSScriptRoot 'Security.psm1')

$script:Validators = @{
    schemaVersion    = { param($v) $v -is [int] -and $v -eq 1 }
    backupRoot       = { param($v) $v -is [string] -and $v.Trim().Length -gt 0 }
    logRetentionDays = { param($v) $v -is [int] -and $v -gt 0 -and $v -le 3650 }
    theme            = { param($v) $v -is [string] -and @('System', 'Light', 'Dark') -contains $v }
    density          = { param($v) $v -is [string] -and @('Comfortable', 'Compact') -contains $v }
    sidebar          = { param($v) $v -is [string] -and @('Expanded', 'Collapsed') -contains $v }
    redactSerials    = { param($v) $v -is [bool] }
}

function Read-WdtSettingsFile {
    param([string]$Path)
    try {
        $json = Get-Content -LiteralPath $Path -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
    } catch {
        throw "Settings file '$Path' could not be read: $($_.Exception.Message)"
    }
    $values = @{}
    foreach ($property in $json.PSObject.Properties) {
        if (-not $script:Validators.ContainsKey($property.Name)) { continue }
        if (-not (& $script:Validators[$property.Name] $property.Value)) {
            throw "Settings file '$Path' has an invalid value for '$($property.Name)'."
        }
        $values[$property.Name] = $property.Value
    }
    $values
}

function Get-WdtConfig {
    <# Merges defaults, machine settings and user settings. See docs/TRD.md. #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$DefaultsPath,
        [string]$MachinePath,
        [string]$UserPath,
        [bool]$Elevated = $false
    )
    if (-not (Test-Path -LiteralPath $DefaultsPath -PathType Leaf)) {
        throw "Default settings file '$DefaultsPath' was not found."
    }
    $merged = Read-WdtSettingsFile $DefaultsPath
    foreach ($layer in @(@{ Path = $MachinePath; IsUser = $false }, @{ Path = $UserPath; IsUser = $true })) {
        if (-not $layer.Path -or -not (Test-Path -LiteralPath $layer.Path -PathType Leaf)) { continue }
        # An elevated run only reads machine settings that an ordinary user could not have planted.
        if ($Elevated -and -not $layer.IsUser -and
            -not ((Test-WdtTrustedPath -Path $layer.Path) -and (Test-WdtTrustedPath -Path (Split-Path -Parent $layer.Path)))) { continue }
        $values = Read-WdtSettingsFile $layer.Path
        # A standard user only chooses how an elevated window looks, never what it does or keeps.
        if ($layer.IsUser -and $Elevated) {
            foreach ($key in @($values.Keys)) { if ($key -notin 'theme', 'density', 'sidebar', 'redactSerials') { $values.Remove($key) } }
        }
        foreach ($key in $values.Keys) { $merged[$key] = $values[$key] }
    }
    $root = $merged['backupRoot']
    if ($Elevated) {
        # The user can override environment variables, so only %ProgramData% is understood, as Windows reports it.
        $root = $root -replace '(?i)%ProgramData%', [Environment]::GetFolderPath('CommonApplicationData').Replace('$', '$$')
        if ($root -match '%[^%\\]+%') { throw "backupRoot must be a full path when running as administrator: $root" }
        $merged['backupRoot'] = $root
    } else { $merged['backupRoot'] = [Environment]::ExpandEnvironmentVariables($root) }
    [pscustomobject]$merged
}
