Set-StrictMode -Version 2.0
Import-Module (Join-Path $PSScriptRoot '..\Inventory\Inventory.psm1')

function Read-WdtInfSections {
    param([string]$Path)
    $sections = @{}
    $current = ''
    foreach ($raw in (Get-Content -LiteralPath $Path)) {
        $line = ($raw -replace ';.*$', '').Trim()
        if (-not $line) { continue }
        if ($line -match '^\[(.+)\]$') {
            $current = $Matches[1].Trim()
            if (-not $sections.ContainsKey($current)) { $sections[$current] = New-Object Collections.ArrayList }
        } elseif ($current) { [void]$sections[$current].Add($line) }
    }
    $sections
}

if (-not ('Wdt.Setup' -as [type])) {
    Add-Type -Namespace Wdt -Name Setup -MemberDefinition @'
[StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
public struct SignerInfo {
    public int Size;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 260)] public string CatalogFile;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 260)] public string Signer;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 260)] public string SignerVersion;
}
[DllImport("setupapi.dll", CharSet = CharSet.Unicode, SetLastError = true)]
static extern bool SetupVerifyInfFile(string inf, IntPtr platform, ref SignerInfo info);

// 0 when the INF is covered by a trusted signature, otherwise the Windows error.
public static uint VerifyInf(string path) {
    var info = new SignerInfo();
    info.Size = Marshal.SizeOf(typeof(SignerInfo));
    return SetupVerifyInfFile(path, IntPtr.Zero, ref info) ? 0u : unchecked((uint)Marshal.GetLastWin32Error());
}
'@
}

function Get-WdtSignatureStatus {
    # Valid, Untrusted or Unsigned. Windows decides whether the catalog really covers the INF.
    param([string]$InfPath, [string]$CatalogPath)
    if (-not $CatalogPath -or -not (Test-Path -LiteralPath $CatalogPath -PathType Leaf)) { return 'Unsigned' }
    if ((Get-AuthenticodeSignature -LiteralPath $CatalogPath).Status.ToString() -eq 'NotSigned') { return 'Unsigned' }
    # 0xE0000241: signed by a publisher this PC already trusts.
    if (@(0, 3758096961) -contains [Wdt.Setup]::VerifyInf($InfPath)) { 'Valid' } else { 'Untrusted' }
}

function Get-WdtInfInfo {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Path)
    $full = (Resolve-Path -LiteralPath $Path).ProviderPath
    $sections = Read-WdtInfSections $full
    $strings = @{}
    if ($sections.ContainsKey('Strings')) {
        foreach ($line in $sections['Strings']) {
            $key, $value = $line -split '=', 2
            if ($null -ne $value) { $strings[$key.Trim()] = $value.Trim().Trim('"') }
        }
    }
    $version = @{}
    if ($sections.ContainsKey('Version')) {
        foreach ($line in $sections['Version']) {
            $key, $value = $line -split '=', 2
            if ($null -eq $value) { continue }
            $value = $value.Trim().Trim('"')
            if ($value -match '^%(.+)%$' -and $strings.ContainsKey($Matches[1])) { $value = $strings[$Matches[1]] }
            $version[$key.Trim()] = $value
        }
    }
    $date = $null; $number = $null
    if ($version.ContainsKey('DriverVer')) {
        $parsed = ConvertFrom-WdtDriverVersion (($version['DriverVer'] -replace '\s*,\s*', ' ') -replace '^(\d)/', '0$1/' -replace '^(\d\d)/(\d)/', '$1/0$2/')
        $date = $parsed.Date; $number = $parsed.Version
    }
    $architectures = @()
    $models = @()
    if ($sections.ContainsKey('Manufacturer')) {
        foreach ($line in $sections['Manufacturer']) {
            $parts = @((($line -split '=', 2)[-1]) -split ',' | ForEach-Object { $_.Trim() })
            $decorations = @($parts | Select-Object -Skip 1)
            $architectures += @($decorations | ForEach-Object { ($_ -split '\.')[0] })
            $models += $parts[0]
            $models += @($decorations | ForEach-Object { "$($parts[0]).$_" })
        }
    }
    $hardwareIds = @()
    foreach ($model in $models) {
        if (-not $sections.ContainsKey($model)) { continue }
        foreach ($line in $sections[$model]) {
            $hardwareIds += @(($line -split '=', 2)[-1] -split ',' | Select-Object -Skip 1 | ForEach-Object { $_.Trim().Trim('"') } | Where-Object { $_ })
        }
    }
    $catalog = $null
    foreach ($key in 'CatalogFile', 'CatalogFile.NTamd64', 'CatalogFile.NT') {
        if ($version.ContainsKey($key)) { $catalog = Join-Path (Split-Path -Parent $full) (Split-Path -Leaf $version[$key]); break }
    }
    [pscustomobject]@{
        Path          = $full
        Name          = Split-Path -Leaf $full
        Provider      = $version['Provider']
        ClassName     = $version['Class']
        Version       = $number
        Date          = $date
        Architectures = @($architectures | Sort-Object -Unique)
        HardwareIds   = @($hardwareIds | Sort-Object -Unique)
        CatalogPath   = $catalog
        Signature     = Get-WdtSignatureStatus $full $catalog
    }
}

function Find-WdtInf {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Path, [switch]$Recurse)
    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        if ($Path -like '*.inf') { (Resolve-Path -LiteralPath $Path).ProviderPath }
        return
    }
    if (-not (Test-Path -LiteralPath $Path -PathType Container)) { return }
    Get-ChildItem -LiteralPath $Path -Filter '*.inf' -File -Recurse:$Recurse | Where-Object { $_.Extension -eq '.inf' } | Sort-Object FullName | ForEach-Object { $_.FullName }
}

function Get-WdtPackageFile {
    <# Every file of the driver package: the INF's folder and below. Links are refused. #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$InfPath)
    $folder = Split-Path -Parent $InfPath
    for ($part = $folder; $part; $part = Split-Path -Parent $part) {
        if ((Get-Item -LiteralPath $part -Force).LinkType -in 'Junction', 'SymbolicLink') { throw "$part is a link to another folder. Copy the driver into a normal folder." }
    }
    $items = @(Get-ChildItem -LiteralPath $folder -Force -Recurse | Select-Object -First 5001)
    if ($items.Count -gt 5000) { throw "$folder holds more than 5000 files. Put the driver in its own folder." }
    $link = @($items | Where-Object { $_.LinkType -in 'Junction', 'SymbolicLink' })
    if ($link.Count) { throw "$($link[0].FullName) is a link. Copy the driver into a normal folder." }
    $items | Where-Object { -not $_.PSIsContainer } | Sort-Object FullName | ForEach-Object { $_.FullName }
}

function Get-WdtPackageFingerprint {
    <# Changes when any file of the package is added, removed, renamed or edited. #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$InfPath)
    $folder = Split-Path -Parent $InfPath
    (@(Get-WdtPackageFile -InfPath $InfPath) | ForEach-Object { '{0}:{1}' -f $_.Substring($folder.Length), (Get-FileHash -LiteralPath $_ -Algorithm SHA256).Hash }) -join ';'
}

