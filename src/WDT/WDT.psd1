@{
    RootModule        = 'WDT.psm1'
    ModuleVersion     = '1.0.0'
    GUID              = 'b7f0c2a4-6d51-4c0e-9a57-3f1f5b0d9c21'
    Description       = 'WinDriver Toolkit engine'
    PowerShellVersion = '5.1'
    NestedModules     = @('Core\Result.psm1', 'Core\Config.psm1', 'Core\Log.psm1', 'Core\Elevation.psm1', 'Core\Security.psm1', 'Core\History.psm1', 'Core\Context.psm1', 'Providers\Tool.psm1', 'Classification\Classification.psm1', 'Safety\Risk.psm1', 'Backup\Manifest.psm1', 'Inventory\Inventory.psm1', 'Install\Inf.psm1', 'Backup\Backup.psm1', 'Safety\Plan.psm1', 'Health\Health.psm1', 'Report\Report.psm1', 'Sources\Sources.psm1', 'Core\Settings.psm1')
    FunctionsToExport = @('New-WdtResult', 'Get-WdtConfig', 'Write-WdtLog', 'Test-WdtElevated', 'Assert-WdtElevated', 'Get-WdtDataRoot', 'ConvertTo-WdtArgumentString', 'ConvertFrom-WdtToolBytes', 'Invoke-WdtTool', 'Get-WdtCapability', 'New-WdtContext', 'Get-WdtCategory', 'Get-WdtUsbInfo', 'Get-WdtRisk', 'Get-WdtInventory', 'ConvertFrom-WdtDriverVersion', 'Get-WdtPackageKey', 'Test-WdtUserWritable', 'Get-WdtAdminOnlySecurity', 'Initialize-WdtDataFolder', 'Invoke-WdtLocked', 'Get-WdtHistory', 'Get-WdtBootPath', 'Get-WdtInfInfo', 'Find-WdtInf', 'Get-WdtPackageFile', 'Get-WdtPackageFingerprint', 'New-WdtBackup', 'Test-WdtBackup', 'Get-WdtBackup', 'New-WdtCleanupPlan', 'New-WdtInstallPlan', 'New-WdtRestorePlan', 'Invoke-WdtPlan', 'Get-WdtHealth', 'Get-WdtSummary', 'Export-WdtReport', 'Get-WdtSource', 'Open-WdtSource', 'Save-WdtUserSettings', 'Test-WdtTrustedPath', 'Remove-WdtOldLog')
    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @()
}
