Set-StrictMode -Version 2.0
Import-Module (Join-Path $PSScriptRoot 'Config.psm1')
Import-Module (Join-Path $PSScriptRoot 'Result.psm1')

function Save-WdtUserSettings {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Context, [Parameter(Mandatory = $true)][hashtable]$Values)
    $path = $Context.UserSettingsPath
    $merged = [ordered]@{}
    if (Test-Path -LiteralPath $path) {
        $current = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($p in $current.PSObject.Properties) { $merged[$p.Name] = $p.Value }
    }
    foreach ($key in $Values.Keys) { $merged[$key] = $Values[$key] }
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $path))
    $temporary = "$path.tmp"
    ConvertTo-Json -InputObject $merged | Set-Content -LiteralPath $temporary -Encoding UTF8
    try {
        [void](Get-WdtConfig -DefaultsPath (Join-Path $Context.AppRoot 'config\defaults.json') -UserPath $temporary)
    } catch {
        Remove-Item -LiteralPath $temporary -Force
        return New-WdtResult -Code 2 -Message 'That setting value is not valid.'
    }
    Move-Item -LiteralPath $temporary -Destination $path -Force
    New-WdtResult -Message 'Settings saved.'
}
