# Builds the real window over fake data, visits every screen and reports what it found as JSON.
param([string]$Root, [string]$ScreenshotDirectory, [ValidateSet('Light', 'Dark')][string]$Theme = 'Light')
$ErrorActionPreference = 'Stop'
$env:WDT_BLOCK_SYSTEM_CHANGES = '1'
. (Join-Path $PSScriptRoot '..\Fixtures\Fake.ps1')
. (Join-Path $PSScriptRoot '..\..\src\Gui\Gui.ps1')
$system = New-FakeSystem
$context = New-FakeContext $system -Elevated $true -Root $Root
$ui = New-WdtGui -Context $context -Synchronous
$ui.Window.WindowStartupLocation = 'Manual'
$ui.Window.Left = -20000
$ui.Window.ShowInTaskbar = $false
$ui.Window.Width = 1366
$ui.Window.Height = 768
$ui.Window.Show()
Set-WdtTheme -Name $Theme
Write-WdtLog -Directory $context.LogDirectory -Level Info -Module 'Operation' -Event 'Cleanup.Start' -OperationId 'x1' -Target 'oem1.inf'
Update-WdtSnapshot
$startNotice = $ui.Named.InfoText.Text
$counts = [ordered]@{}
foreach ($screen in Get-WdtScreenName) {
    Show-WdtScreen $screen
    $ui.Window.UpdateLayout()
    $counts[$screen] = Get-WdtRowCount $screen
    if ($ScreenshotDirectory) { Save-WdtScreenshot (Join-Path $ScreenshotDirectory "$Theme-$screen.png") }
}

# Protected rows stay unselected even with Select All.
Show-WdtScreen 'Cleanup'
Select-WdtAllRows
$selected = @(Get-WdtSelectedRows 'Cleanup')
# A plan preview lists the exact command and needs every CAUTION item acknowledged.
Show-WdtPlan -Built (New-WdtCleanupPlan -Context $context -PublishedName 'oem1.inf', 'oem10.inf')
$beforeAck = $ui.Named.DialogConfirm.IsEnabled
if ($ScreenshotDirectory) { $ui.Window.UpdateLayout(); Save-WdtScreenshot (Join-Path $ScreenshotDirectory "$Theme-PlanDialog.png") }
foreach ($box in $ui.Named.DialogAcks.Children) { $box.IsChecked = $true }
$afterAck = $ui.Named.DialogConfirm.IsEnabled
$preview = $ui.Named.DialogBody.Text
$changesBefore = @($system.Calls | Where-Object { $_ -match '^/(add|delete)-driver' }).Count

function Invoke-Click($Name) { $ui.Named[$Name].RaiseEvent((New-Object Windows.RoutedEventArgs ([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) }
# Confirming runs exactly the previewed commands against the fake system.
Invoke-Click 'DialogConfirm'
$run = [ordered]@{ title = $ui.Named.DialogTitle.Text; body = $ui.Named.DialogBody.Text; commands = @($system.Calls | Where-Object { $_ -match '^/delete-driver' }) }
Invoke-Click 'DialogCancel'
Show-WdtScreen 'Backup'
$ui.Named.BackupAll.IsChecked = $false
($ui.Named.BackupGrid.ItemsSource | Where-Object PublishedInf -eq 'oem3.inf').Selected = $true
Invoke-Click 'BackupCreateButton'
$backupMessage = $ui.Named.InfoText.Text
Show-WdtScreen 'Reports'
Invoke-Click 'ReportGenerate'
$reports = $ui.Named.ReportGrid.Items.Count
function Get-Text($Name) { if ($ui.Named[$Name].Visibility -eq 'Visible') { $ui.Named["$($Name)Text"].Text } else { '' } }
$design = [ordered]@{}
Show-WdtScreen 'Inventory'
$design.filterShown = [string]$ui.Named.RiskFilter.Visibility
$ui.Named.RiskFilter.SelectedItem = 'CAUTION'
$design.filtered = $ui.Named.InventoryGrid.Items.Count
$design.cautionOnly = @($ui.Named.InventoryGrid.ItemsSource | Where-Object Risk -ne 'CAUTION').Count
$ui.Named.SearchBox.Text = 'no-such-device'
$design.emptyFiltered = Get-Text 'EmptyState'
Invoke-Click 'ClearFilters'
$design.afterClear = $ui.Named.InventoryGrid.Items.Count
$design.emptyAfterClear = Get-Text 'EmptyState'
Show-WdtScreen 'Dashboard'
$design.filterOnDashboard = [string]$ui.Named.RiskFilter.Visibility
Set-WdtDensity 'Compact'
$design.compactRow = $ui.Named.InventoryGrid.RowHeight
Set-WdtSidebar 'Collapsed'
$design.sidebarWidth = $ui.Named.SidebarColumn.Width.Value
Show-WdtScreen 'Health'
$design.healthBefore = $ui.Named.HealthInstall.IsEnabled
$ui.Named.HealthGrid.SelectedItem = @($ui.Named.HealthGrid.ItemsSource | Where-Object Type -eq 'Missing driver')[0]
$design.healthMissing = $ui.Named.HealthInstall.IsEnabled
$ui.Data.Health = @(); Update-WdtView
$design.healthEmpty = Get-Text 'EmptyState'
$second = New-WdtGui -Context $context -Synchronous
$design.reportsAfterRestart = $second.Named.ReportGrid.Items.Count
$ui.Window.Close()
[ordered]@{
    counts = $counts; selectedProtected = @($selected | Where-Object Risk -eq 'PROTECTED').Count; selected = $selected.Count
    confirmBeforeAck = $beforeAck; confirmAfterAck = $afterAck; preview = $preview
    errors = @($ui.Errors); changes = $changesBefore; run = $run; backupMessage = $backupMessage; reports = $reports; startNotice = $startNotice; design = $design
} | ConvertTo-Json -Depth 4
