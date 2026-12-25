Set-StrictMode -Version 2.0
Import-Module (Join-Path $PSScriptRoot 'Config.psm1')
Import-Module (Join-Path $PSScriptRoot 'Elevation.psm1')
Import-Module (Join-Path $PSScriptRoot 'Security.psm1')

function Get-WdtBootService {
    # Services with Start=0 are loaded by the boot loader.
    $key = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey('SYSTEM\CurrentControlSet\Services')
    foreach ($name in $key.GetSubKeyNames()) {
        try {
            $service = $key.OpenSubKey($name)
            if ($service -and $service.GetValue('Start', $null) -eq 0) { $name }
        } catch { Write-Verbose "Service $name could not be read." }
    }
}

function New-WdtContext {
    <# Everything an engine command needs. Tests pass a fake Runner and temporary folders. #>
    [CmdletBinding()]
    param(
        [scriptblock]$Runner,
        [bool]$Elevated = (Test-WdtElevated),
        [string]$DataRoot,
        [string]$BackupRoot,
        [string[]]$BootServices
    )
    $appRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
    if (-not $DataRoot) { $DataRoot = Get-WdtDataRoot -Elevated $Elevated }
    # Before anything is logged: an elevated run must not write where someone else set a trap.
    if ($Elevated) { Initialize-WdtDataFolder -Path (Join-Path $DataRoot 'Logs') -Elevated $true }
    $userSettings = Join-Path (Get-WdtDataRoot -Elevated $false) 'settings.json'
    $config = Get-WdtConfig -DefaultsPath (Join-Path $appRoot 'config\defaults.json') `
        -MachinePath (Join-Path (Get-WdtDataRoot -Elevated $true) 'settings.json') -UserPath $userSettings -Elevated $Elevated
    if (-not $BackupRoot) {
        $BackupRoot = $config.backupRoot
        # Without elevation, do not create the machine-wide backup folder with user permissions.
        $programData = [Environment]::GetFolderPath('CommonApplicationData')
        if (-not $Elevated -and $BackupRoot.StartsWith((Join-Path $programData 'WinDriverToolkit'), [StringComparison]::OrdinalIgnoreCase)) {
            $BackupRoot = Join-Path $DataRoot 'Backups'
        }
    }
    $known = $true
    if ($null -eq $BootServices) { $BootServices = @(Get-WdtBootService) }
    if (-not $BootServices.Count) { $known = $false }
    [pscustomobject]@{
        AppRoot           = $appRoot
        Runner            = $Runner
        Elevated          = $Elevated
        DataRoot          = $DataRoot
        LogDirectory      = Join-Path $DataRoot 'Logs'
        BackupRoot        = $BackupRoot
        Config            = $config
        UserSettingsPath  = $userSettings
        BootServices      = $BootServices
        BootServicesKnown = $known
    }
}
