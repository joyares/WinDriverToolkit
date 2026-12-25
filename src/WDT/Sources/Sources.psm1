# Official vendor pages only. Nothing is downloaded or installed.
Set-StrictMode -Version 2.0
Import-Module (Join-Path $PSScriptRoot '..\Core\Result.psm1')

$script:Catalog = (Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\..\..\config\sources.json') -Raw -Encoding UTF8 | ConvertFrom-Json).sources

function Get-WdtSource {
    [CmdletBinding()]
    param($Snapshot, [string]$Machine)
    $hardware = ''
    if ($Snapshot) { $hardware = @($Snapshot.Devices | ForEach-Object { $_.InstanceId }) -join "`n" }
    if (-not $Machine -and $Snapshot) {
        try { $bios = Get-ItemProperty 'HKLM:\HARDWARE\DESCRIPTION\System\BIOS'; $Machine = "$($bios.SystemManufacturer) $($bios.SystemProductName)" }
        catch { $Machine = '' }
    }
    foreach ($s in $script:Catalog) {
        $suggested = $false
        if ($Snapshot) {
            if (-not $s.match) { $suggested = $true }
            elseif ($s.category -eq 'PC Manufacturers') { $suggested = $Machine -match $s.match }
            else { $suggested = $hardware -match $s.match }
        }
        [pscustomobject]@{ Name = $s.name; Category = $s.category; Url = $s.url; Note = $s.note; Verified = [bool]$s.verified; Suggested = [bool]$suggested }
    }
}

function Open-WdtSource {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Url, [scriptblock]$Launcher = { param($u) Start-Process $u })
    $match = @($script:Catalog | Where-Object { $_.url -ceq $Url })
    if (-not $match.Count -or $Url -notlike 'https://*') { return New-WdtResult -Code 5 -Message 'Only links from the built-in catalog can be opened.' }
    & $Launcher $Url
    New-WdtResult -Message "Opened $Url"
}
