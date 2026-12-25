# WinDriver Toolkit desktop interface. Presentation only: every driver action goes through the WDT module.
# Dot-source this file, then call New-WdtGui.

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms
Import-Module (Join-Path $PSScriptRoot '..\WDT\WDT.psd1')
Import-Module (Join-Path $PSScriptRoot 'ViewModels\Rows.psm1')

$script:GuiRoot = $PSScriptRoot
$script:Screens = [ordered]@{
    Dashboard = 'Dashboard'; Usb = 'USB Drivers'; Other = 'Other Drivers'; Inventory = 'Inventory'
    Backup = 'Backup & Restore'; Install = 'Install Drivers'; Cleanup = 'Cleanup'; Health = 'Health Check'
    Online = 'Online Sources'; Reports = 'Reports'; Cli = 'CLI Console'; Settings = 'Settings'
}
$script:ScreenGrid = @{
    Dashboard = 'RecentGrid'; Usb = 'UsbGrid'; Other = 'OtherGrid'; Inventory = 'InventoryGrid'; Backup = 'BackupGrid'
    Install = 'InstallGrid'; Cleanup = 'CleanupGrid'; Health = 'HealthGrid'; Reports = 'ReportGrid'
}
$script:ui = $null

function Read-WdtXaml([string]$RelativePath) {
    # XAML is only ever read from the program folder.
    $text = Get-Content -LiteralPath (Join-Path $script:GuiRoot $RelativePath) -Raw -Encoding UTF8
    [pscustomobject]@{ Element = [Windows.Markup.XamlReader]::Parse($text); Names = @([regex]::Matches($text, 'x:Name="(\w+)"') | ForEach-Object { $_.Groups[1].Value }) }
}

function Invoke-WdtSafe([scriptblock]$Action) {
    try { & $Action } catch {
        [void]$script:ui.Errors.Add("$($_.Exception.Message) @ $($_.InvocationInfo.ScriptLineNumber)")
        Show-WdtInfo "Something went wrong: $($_.Exception.Message)"
    }
}

function Show-WdtInfo([string]$Text) {
    $script:ui.Named.InfoText.Text = $Text
    $script:ui.Named.InfoBar.Visibility = 'Visible'
}

function Set-WdtTheme {
    param([ValidateSet('System', 'Light', 'Dark')][string]$Name = 'System')
    $effective = $Name
    if ($Name -eq 'System') {
        $light = 1
        try { $light = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -ErrorAction Stop).AppsUseLightTheme } catch { $light = 1 }
        $effective = if ($light -eq 0) { 'Dark' } else { 'Light' }
    }
    $theme = (Read-WdtXaml "Themes\$($effective)Theme.xaml").Element
    if ([Windows.SystemParameters]::HighContrast) {
        foreach ($key in @($theme.Keys)) {
            $color = switch -Regex ($key) {
                'Text\.OnAccent' { [Windows.SystemColors]::HighlightTextColor; break }
                'Accent|Selected|Focus' { [Windows.SystemColors]::HighlightColor; break }
                'Text|\.Fg|Border' { [Windows.SystemColors]::WindowTextColor; break }
                default { [Windows.SystemColors]::WindowColor }
            }
            $theme[$key] = New-Object Windows.Media.SolidColorBrush $color
        }
    }
    [Windows.Application]::Current.Resources.MergedDictionaries[0] = $theme
    $script:ui.Theme = $effective
}

# ---------------------------------------------------------------- background work

function Start-WdtTask {
    <#
      Runs $Work in a background runspace so the window stays responsive; $Done runs on the UI thread.
      $Work receives ($context, $arguments, $sync) and must not use variables from this file.
    #>
    param([string]$Label, [scriptblock]$Work, [hashtable]$Arguments = @{}, [scriptblock]$Done)
    $ui = $script:ui
    if ($ui.Task) { Show-WdtInfo 'Another operation is still running.'; return }
    $sync = [hashtable]::Synchronized(@{ Cancel = $false; Progress = '' })
    $ui.Sync = $sync
    $ui.Named.StatusText.Text = $Label
    if ($ui.Synchronous) {
        Invoke-WdtSafe { & $Done (& $Work $ui.Context $Arguments $sync) }
        Update-WdtStatus
        return
    }
    $shell = [powershell]::Create()
    [void]$shell.AddScript({
            param($module, $workText, $arguments, $sync, $backupRoot)
            $ErrorActionPreference = 'Stop'
            $env:PSModulePath = $env:PSModulePath
            Import-Module $module
            $context = New-WdtContext
            if ($backupRoot) { $context.BackupRoot = $backupRoot }
            & ([scriptblock]::Create($workText)) $context $arguments $sync
        }).AddArgument((Join-Path $script:GuiRoot '..\WDT\WDT.psd1')).AddArgument($Work.ToString()).AddArgument($Arguments).AddArgument($sync).AddArgument($ui.Context.BackupRoot)
    $ui.Task = @{ Shell = $shell; Handle = $shell.BeginInvoke(); Done = $Done; Label = $Label; Started = Get-Date }
    $ui.Named.Busy.Visibility = 'Visible'
    $ui.Timer.Start()
}

function Watch-WdtTask {
    $ui = $script:ui
    $task = $ui.Task
    if (-not $task) { $ui.Timer.Stop(); return }
    if ($ui.Sync.Progress -and $ui.Named.DialogProgress.Visibility -eq 'Visible') {
        $index, $count, $target = $ui.Sync.Progress -split '\|', 3
        $ui.Named.DialogProgress.Maximum = [int]$count
        $ui.Named.DialogProgress.Value = [int]$index - 1
        $elapsed = [int]((Get-Date) - $task.Started).TotalSeconds
        $ui.Named.DialogBody.Text = "Step $index of $count`n$target`nElapsed: $elapsed s"
    }
    if (-not $task.Handle.IsCompleted) { return }
    $ui.Task = $null
    $ui.Timer.Stop()
    $ui.Named.Busy.Visibility = 'Collapsed'
    Invoke-WdtSafe {
        try { $output = @($task.Shell.EndInvoke($task.Handle)) } finally { $task.Shell.Dispose() }
        & $task.Done $output
    }
    Update-WdtStatus
}

function Update-WdtStatus {
    $ui = $script:ui
    if ($ui.Data) {
        $s = $ui.Data.Summary
        $links = if ($s.LinksAvailable) { $s.Source } else { "$($s.Source) (device links unavailable, cleanup disabled)" }
        $ui.Named.StatusText.Text = "Snapshot $($ui.Data.Taken.ToString('HH:mm:ss'))  |  $links  |  $($s.DeviceCount) devices, $($s.PackageCount) packages"
    }
}

# ---------------------------------------------------------------- data

function Update-WdtSnapshot {
    Start-WdtTask -Label 'Reading devices and driver packages...' -Work {
        param($context, $arguments, $sync)
        $snapshot = Get-WdtInventory -Context $context
        [pscustomobject]@{
            Snapshot = $snapshot
            Summary  = Get-WdtSummary -Context $context -Snapshot $snapshot
            Health   = @(Get-WdtHealth -Snapshot $snapshot)
            Backups  = @(Get-WdtBackup -Context $context)
            Sources  = @(Get-WdtSource -Snapshot $snapshot)
        }
    } -Done {
        param($output)
        $data = @($output)[-1]
        $ui = $script:ui
        $ui.Data = $data
        $data | Add-Member -NotePropertyName Taken -NotePropertyValue (Get-Date) -Force
        $ui.Rows = @{
            Devices = @($data.Snapshot.Devices | ForEach-Object { ConvertTo-WdtDeviceRow $_ })
            Packages = @($data.Snapshot.Packages | ForEach-Object { ConvertTo-WdtPackageRow $_ })
            Backup = @($data.Snapshot.Packages | ForEach-Object { ConvertTo-WdtPackageRow $_ })
            Cleanup = @($data.Snapshot.Packages | ForEach-Object { ConvertTo-WdtPackageRow $_ })
        }
        Update-WdtLists
        Update-WdtView
        if (-not $ui.WarnedUnfinished) {
            $ui.WarnedUnfinished = $true
            $open = @($data.Summary.Recent | Where-Object Outcome -eq 'Unfinished')
            if ($open.Count) { Show-WdtInfo "A $($open[0].Action.ToLower()) operation did not finish. Check the devices and the log before making more changes; nothing is resumed automatically." }
        }
    }
}

$script:PackageScreens = @('Backup', 'Cleanup')
$script:FilterScreens = @('Usb', 'Other', 'Inventory', 'Backup', 'Cleanup')

function Set-WdtRiskChoices {
    $ui = $script:ui
    $packagesOnly = $ui.Screen -in $script:PackageScreens -or ($ui.Screen -eq 'Inventory' -and $ui.Named.InvThird.IsChecked)
    $items = @('All', 'SAFE', 'CAUTION', 'PROTECTED')
    if (-not $packagesOnly) { $items += 'Problem', 'Disconnected' }
    if (@($ui.Named.RiskFilter.Items).Count -ne $items.Count) { Set-WdtChoice 'RiskFilter' $items }
    $ui.Named.RiskFilter.Visibility = if ($ui.Screen -in $script:FilterScreens) { 'Visible' } else { 'Collapsed' }
}

function Update-WdtEmptyState {
    $ui = $script:ui
    $n = $ui.Named
    $text = ''
    $canClear = $false
    $grid = Get-WdtActiveGrid
    $tableScreen = $ui.Screen -in $script:FilterScreens + 'Health' -and -not ($ui.Screen -eq 'Backup' -and $n.BackupTabHistory.IsChecked)
    if ($tableScreen -and $grid -and $grid.Items.Count -eq 0) {
        $narrowed = $n.SearchBox.Text -or ($ui.Screen -in $script:FilterScreens -and $n.RiskFilter.SelectedIndex -gt 0) -or
        ($ui.Screen -eq 'Usb' -and ($n.UsbVendor.SelectedIndex -gt 0 -or $n.UsbState.SelectedIndex -gt 0)) -or
        ($ui.Screen -eq 'Other' -and $n.OtherCategory.SelectedIndex -gt 0)
        if ($narrowed) { $text = 'No drivers match your current search or filter.'; $canClear = $true }
        else {
            $text = switch ($ui.Screen) {
                'Usb' { 'No devices in this tab. Connect a phone in ADB, Fastboot, EDL or Preloader mode and rescan.' }
                'Health' { 'No missing drivers, device errors, unsigned packages, or inconsistencies found.' }
                'Cleanup' { 'No cleanup candidates in this tab.' }
                default { 'Nothing to show here.' }
            }
        }
    }
    $n.EmptyStateText.Text = $text
    $n.EmptyState.Visibility = if ($text) { 'Visible' } else { 'Collapsed' }
    $n.ClearFilters.Visibility = if ($canClear) { 'Visible' } else { 'Collapsed' }
}

function Clear-WdtFilters {
    $n = $script:ui.Named
    $n.SearchBox.Text = ''
    foreach ($name in 'RiskFilter', 'UsbVendor', 'UsbState', 'OtherCategory') { if ($n[$name].Items.Count) { $n[$name].SelectedIndex = 0 } }
    Update-WdtView
}

function Set-WdtDensity([string]$Density) {
    $height = if ($Density -eq 'Compact') { 32 } else { 38 }
    foreach ($control in @($script:ui.Named.Values)) { if ($control -is [Windows.Controls.DataGrid]) { $control.RowHeight = $height } }
}

function Set-WdtSidebar([string]$State) {
    $collapse = $State -eq 'Collapsed'
    $script:ui.Named.SidebarColumn.Width = New-Object Windows.GridLength $(if ($collapse) { 56 } else { 220 })
    foreach ($screen in Get-WdtScreenName) { $script:ui.Named["Label$screen"].Visibility = if ($collapse) { 'Collapsed' } else { 'Visible' } }
}

function Get-WdtReportListPath { Join-Path $script:ui.Context.DataRoot 'recent-reports.json' }

function Restore-WdtReportList {
    $path = Get-WdtReportListPath
    if (-not (Test-Path -LiteralPath $path)) { return }
    try {
        foreach ($entry in @(Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json)) {
            foreach ($item in @($entry)) { if ($item.Path -and (Test-Path -LiteralPath $item.Path)) { [void]$script:ui.Reports.Add($item) } }
        }
    } catch { Write-Verbose 'The recent report list could not be read.' }
    Set-WdtItems 'ReportGrid' $script:ui.Reports
}

function Save-WdtReportList {
    while ($script:ui.Reports.Count -gt 10) { $script:ui.Reports.RemoveAt(10) }
    [void][IO.Directory]::CreateDirectory($script:ui.Context.DataRoot)
    ConvertTo-Json -InputObject @($script:ui.Reports.ToArray()) | Set-Content -LiteralPath (Get-WdtReportListPath) -Encoding UTF8
}

function Set-WdtItems($Grid, $Rows) { $script:ui.Named[$Grid].ItemsSource = [object[]]@($Rows | Where-Object { $null -ne $_ }) }

function Set-WdtChoice($Box, [string[]]$Items) {
    $combo = $script:ui.Named[$Box]
    $current = [string]$combo.SelectedItem
    $combo.Items.Clear()
    foreach ($item in $Items) { [void]$combo.Items.Add($item) }
    if ($Items -contains $current) { $combo.SelectedItem = $current } else { $combo.SelectedIndex = 0 }
}

function Update-WdtLists {
    # Filter choices that depend on the snapshot.
    $rows = $script:ui.Rows.Devices
    $usb = @($rows | Where-Object { $_.Source.Usb })
    Set-WdtChoice 'UsbVendor' (@('All vendors') + @($usb | ForEach-Object Vendor | Sort-Object -Unique))
    $other = @($rows | Where-Object { -not ($_.Source.Usb -and $_.Source.Usb.IsAndroid) })
    Set-WdtChoice 'OtherCategory' (@('All categories') + @($other | Group-Object Category | Sort-Object Name | ForEach-Object { "$($_.Name) ($($_.Count))" }))
}

function Get-WdtTab([string[]]$Names) { @($Names | Where-Object { $script:ui.Named[$_].IsChecked })[0] }

function Update-WdtView {
    $ui = $script:ui
    $n = $ui.Named
    if (-not $ui.Data) { return }
    $data = $ui.Data
    $s = $data.Summary
    $search = $n.SearchBox.Text
    Set-WdtRiskChoices
    $filter = if ($n.RiskFilter.SelectedItem) { [string]$n.RiskFilter.SelectedItem } else { 'All' }
    switch ($ui.Screen) {
        'Dashboard' {
            $n.KpiPackagesValue.Text = $s.PackageCount; $n.KpiPackagesLabel.Text = 'Third-party driver packages'
            $n.KpiDevicesValue.Text = $s.PresentCount; $n.KpiDevicesLabel.Text = "Devices present ($($s.DeviceCount) known)"
            $n.KpiProblemsValue.Text = $s.ProblemCount; $n.KpiProblemsLabel.Text = "Problem devices ($($s.MissingCount) missing a driver)"
            $n.KpiUnusedValue.Text = $s.UnusedCount; $n.KpiUnusedLabel.Text = "Unused package candidates ($($s.SupersededCount) superseded)"
            $elevation = if ($s.Elevated) { 'Administrator' } else { 'Standard user' }
            $links = if ($s.LinksAvailable) { 'available' } else { 'not available' }
            $n.SystemText.Text = "Windows: $($s.Windows) ($($s.Architecture))`nPowerShell: $($s.PowerShell)`nAccount: $elevation`nScan: $($s.DurationMs) ms via $($s.Source)`nDevice associations: $links"
            $latest = if ($s.LatestBackup) { $s.LatestBackup } else { 'none yet' }
            $n.BackupText.Text = "Verified backups: $($s.BackupCount)`nNeeding attention: $($s.IncompleteCount)`nLatest: $latest`nFolder: $($s.BackupRoot)"
            Set-WdtItems 'RecentGrid' $s.Recent
        }
        'Usb' {
            $rows = @($ui.Rows.Devices | Where-Object { $_.Source.Usb })
            $rows = @(switch (Get-WdtTab 'UsbAll', 'UsbAdb', 'UsbEdl', 'UsbGeneric') {
                    'UsbAdb' { $rows | Where-Object { $_.Mode -in 'ADB', 'Fastboot' } }
                    'UsbEdl' { $rows | Where-Object { $_.Mode -in 'EDL', 'Preloader' } }
                    'UsbGeneric' { $rows | Where-Object { -not $_.Source.Usb.IsAndroid } }
                    default { $rows | Where-Object { $_.Source.Usb.IsAndroid } }
                })
            if ($n.UsbVendor.SelectedIndex -gt 0) { $rows = @($rows | Where-Object Vendor -eq $n.UsbVendor.SelectedItem) }
            if ($n.UsbState.SelectedIndex -gt 0) { $rows = @($rows | Where-Object State -eq $n.UsbState.SelectedItem) }
            $rows = @(Select-WdtRow -Rows $rows -Search $search -Filter $filter)
            Set-WdtItems 'UsbGrid' $rows
            $n.UsbCount.Text = "$($rows.Count) device(s). Vendor and mode come from USB identifiers and can be wrong for unknown hardware."
        }
        'Other' {
            $rows = @($ui.Rows.Devices | Where-Object { -not ($_.Source.Usb -and $_.Source.Usb.IsAndroid) })
            if ($n.OtherCategory.SelectedIndex -gt 0) {
                $category = [string]$n.OtherCategory.SelectedItem -replace ' \(\d+\)$', ''
                $rows = @($rows | Where-Object Category -eq $category)
            }
            $rows = @(Select-WdtRow -Rows $rows -Search $search -Filter $filter)
            Set-WdtItems 'OtherGrid' $rows
            $hint = if ([string]$n.OtherCategory.SelectedItem -like 'Network*') { ' Export the network driver before reinstalling Windows: you may have no connection afterwards.' } else { '' }
            $n.OtherCount.Text = "$($rows.Count) device(s).$hint"
        }
        'Inventory' {
            $tab = Get-WdtTab 'InvAll', 'InvThird', 'InvInbox', 'InvProblem'
            if ($tab -eq 'InvThird') {
                $rows = @(Select-WdtRow -Rows $ui.Rows.Packages -Search $search -Filter $filter)
                Set-WdtItems 'PackageGrid' $rows
                $n.PackageGrid.Visibility = 'Visible'; $n.InventoryGrid.Visibility = 'Collapsed'
                $n.InventoryCount.Text = "$($rows.Count) third-party package(s)"
            } else {
                $rows = @($ui.Rows.Devices)
                if ($tab -eq 'InvInbox') { $rows = @($rows | Where-Object { $_.PublishedInf -like '*.inf' -and $_.PublishedInf -notlike 'oem*' }) }
                if ($tab -eq 'InvProblem') { $rows = @($rows | Where-Object { $_.Source.ProblemCode }) }
                $rows = @(Select-WdtRow -Rows $rows -Search $search -Filter $filter)
                Set-WdtItems 'InventoryGrid' $rows
                $n.PackageGrid.Visibility = 'Collapsed'; $n.InventoryGrid.Visibility = 'Visible'
                $n.InventoryCount.Text = "$($rows.Count) device(s)"
            }
        }
        'Backup' {
            Set-WdtItems 'BackupGrid' (Select-WdtRow -Rows $ui.Rows.Backup -Search $search -Filter $filter)
            $n.BackupPath.Text = $ui.Context.BackupRoot
            try {
                $drive = New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($ui.Context.BackupRoot))
                $n.BackupSpace.Text = 'Free space: {0:N1} GB' -f ($drive.AvailableFreeSpace / 1GB)
            } catch { $n.BackupSpace.Text = 'Free space: unavailable' }
            Update-WdtSelectionText
            $history = @($data.Backups | Select-Object Id, OsBuild, PackageCount, @{ n = 'SizeMB'; e = { [Math]::Round($_.SizeBytes / 1MB, 1) } }, Status, Path, Packages)
            Set-WdtItems 'HistoryGrid' $history
        }
        'Cleanup' {
            $rows = @($ui.Rows.Cleanup)
            $disconnected = @{}
            $present = @{}
            foreach ($d in $data.Snapshot.Devices) { $present[$d.InstanceId] = $d.Present }
            foreach ($p in $data.Snapshot.Packages) {
                if (@($p.DeviceIds).Count -and -not @($p.DeviceIds | Where-Object { $present[$_] }).Count) { $disconnected[$p.PublishedName] = $true }
            }
            $rows = @(switch (Get-WdtTab 'CleanAll', 'CleanUnused', 'CleanSuperseded', 'CleanDisconnected') {
                    'CleanUnused' { $rows | Where-Object { $_.DeviceCount -eq 0 } }
                    'CleanSuperseded' { $rows | Where-Object Superseded }
                    'CleanDisconnected' { $rows | Where-Object { $disconnected[$_.PublishedInf] } }
                    default { $rows | Where-Object { $_.DeviceCount -eq 0 -or $_.Superseded -or $disconnected[$_.PublishedInf] } }
                })
            Set-WdtItems 'CleanupGrid' (Select-WdtRow -Rows $rows -Search $search -Filter $filter)
            Update-WdtSelectionText
        }
        'Health' {
            $findings = @($data.Health)
            if ($search) { $findings = @($findings | Where-Object { "$($_.Name) $($_.PublishedInf) $($_.Type)".IndexOf($search, [StringComparison]::OrdinalIgnoreCase) -ge 0 }) }
            Set-WdtItems 'HealthGrid' ($findings | Sort-Object @{ e = { @('Error', 'Warning', 'Info').IndexOf($_.Severity) } }, Type, Name | Select-Object Severity, Type, Name, @{ n = 'ProblemCode'; e = { if ($_.ProblemCode) { $_.ProblemCode } else { '' } } }, PublishedInf, Action, Detail, Target)
            $counts = @($data.Health | Group-Object Type | ForEach-Object { "$($_.Name): $($_.Count)" })
            $n.HealthSummary.Text = if ($counts.Count) { $counts -join '   ' } else { 'No problems were found.' }
        }
        'Online' { Update-WdtOnline }
        'Settings' {
            $n.SettingPaths.Text = "Logs: $($ui.Context.LogDirectory)`nData: $($ui.Context.DataRoot)`nSettings file: $($ui.Context.UserSettingsPath)"
            $n.SettingSafety.Text = "Every change is previewed first and needs confirmation.`nPROTECTED packages can never be removed.`nA verified recovery backup is made before cleanup.`nCleanup never uses /force or /uninstall.`nWindows offers no guaranteed rollback for driver changes."
            $capability = Get-WdtCapability
            $n.SettingAbout.Text = "WinDriver Toolkit 1.0.0 - Windows 11 Driver Management & Maintenance`nOS build $([Environment]::OSVersion.Version.Build)`nNo telemetry is collected and nothing is sent over the network.`n$(($capability.PSObject.Properties | ForEach-Object { "$($_.Name): $($_.Value)" }) -join '; ')"
        }
    }
    Update-WdtEmptyState
}

function Update-WdtOnline {
    $ui = $script:ui
    $n = $ui.Named
    if (-not $ui.Data) { return }
    $search = $n.OnlineSearch.Text
    $category = [string]$n.OnlineCategory.SelectedItem
    $n.OnlineCards.Children.Clear()
    $sources = @($ui.Data.Sources | Where-Object {
            ($n.OnlineCategory.SelectedIndex -le 0 -or $_.Category -eq $category) -and
            (-not $search -or "$($_.Name) $($_.Note) $($_.Category)".IndexOf($search, [StringComparison]::OrdinalIgnoreCase) -ge 0)
        } | Sort-Object @{ e = 'Suggested'; Descending = $true }, Name)
    foreach ($source in $sources) {
        $card = New-Object Windows.Controls.Border
        $card.SetResourceReference([Windows.FrameworkElement]::StyleProperty, 'Card.Default')
        $card.Width = 300; $card.Height = 170; $card.Margin = '0,0,12,12'
        $panel = New-Object Windows.Controls.DockPanel
        $open = New-Object Windows.Controls.Button
        $open.Content = 'Open in browser'; $open.Tag = $source.Url; $open.HorizontalAlignment = 'Left'; $open.ToolTip = $source.Url
        [Windows.Automation.AutomationProperties]::SetName($open, "Open $($source.Name) support page")
        $open.Add_Click({ param($button) Invoke-WdtSafe { $r = Open-WdtSource -Url ([string]$button.Tag); if (-not $r.Success) { Show-WdtInfo $r.Message } } })
        [Windows.Controls.DockPanel]::SetDock($open, 'Bottom')
        [void]$panel.Children.Add($open)
        $flag = if ($source.Suggested) { 'Suggested for this PC  |  ' } else { '' }
        $check = if ($source.Verified) { '' } else { '  (link not machine-verified)' }
        foreach ($line in @(@($source.Name, 'Type.SectionTitle'), @("$flag$($source.Category)$check", 'Type.Caption'), @($source.Note, 'Type.Body'))) {
            $block = New-Object Windows.Controls.TextBlock
            $block.Text = $line[0]
            $block.SetResourceReference([Windows.FrameworkElement]::StyleProperty, $line[1])
            [Windows.Controls.DockPanel]::SetDock($block, 'Top')
            [void]$panel.Children.Add($block)
        }
        $card.Child = $panel
        [void]$n.OnlineCards.Children.Add($card)
    }
}

# ---------------------------------------------------------------- navigation and selection

function Get-WdtScreenName { @($script:Screens.Keys) }

function Show-WdtScreen([string]$Name) {
    $ui = $script:ui
    $ui.Screen = $Name
    $ui.Named.ViewHost.Content = $ui.Views[$Name]
    $ui.Named.PageTitle.Text = $script:Screens[$Name]
    $ui.Named["Nav$Name"].IsChecked = $true
    Hide-WdtInspector
    Update-WdtView
}

function Get-WdtActiveGrid {
    $name = $script:ScreenGrid[$script:ui.Screen]
    if ($script:ui.Screen -eq 'Inventory' -and $script:ui.Named.PackageGrid.Visibility -eq 'Visible') { $name = 'PackageGrid' }
    if ($name) { $script:ui.Named[$name] }
}

function Get-WdtRowCount([string]$Screen) {
    if ($Screen -eq 'Online') { return $script:ui.Named.OnlineCards.Children.Count }
    $name = $script:ScreenGrid[$Screen]
    if ($name) { $script:ui.Named[$name].Items.Count } else { 0 }
}

function Get-WdtSelectedRows([string]$Screen) {
    $grid = $script:ui.Named[$script:ScreenGrid[$Screen]]
    @($grid.ItemsSource | Where-Object { $_.Selected })
}

function Select-WdtAllRows {
    $grid = Get-WdtActiveGrid
    if (-not $grid) { return }
    foreach ($row in $grid.ItemsSource) { if ($row.PSObject.Properties['Selectable'] -and $row.Selectable) { $row.Selected = $true } }
    $grid.Items.Refresh()
    Update-WdtSelectionText
}

function Update-WdtSelectionText {
    $n = $script:ui.Named
    if (-not $script:ui.Rows) { return }
    $backup = @($script:ui.Rows.Backup | Where-Object Selected).Count
    $n.BackupSelection.Text = if ($n.BackupAll.IsChecked) { 'All third-party packages will be exported.' } else { "$backup package(s) selected" }
    $cleanup = @($script:ui.Rows.Cleanup | Where-Object Selected)
    $caution = @($cleanup | Where-Object Risk -eq 'CAUTION').Count
    $n.CleanupSummary.Text = "$($cleanup.Count) selected, $caution need acknowledgement. Superseded does not mean safe to remove."
}

function Get-WdtPackageName($Rows) { @($Rows | ForEach-Object PublishedInf | Where-Object { $_ -match '^oem\d+\.inf$' } | Sort-Object -Unique) }

# ---------------------------------------------------------------- details inspector

function Show-WdtInspector($Row) {
    $n = $script:ui.Named
    $source = $Row.Source
    $lines = @()
    foreach ($property in $source.PSObject.Properties) {
        if ($property.Name -in 'Usb', 'RiskReason', 'Risk') { continue }
        $value = $property.Value
        if ($value -is [array]) { $value = $value -join "`n    " }
        if ($value -is [datetime]) { $value = $value.ToString('yyyy-MM-dd') }
        if ($null -eq $value -or "$value" -eq '') { $value = 'Unavailable' }
        $lines += "$($property.Name):`n    $value"
    }
    if ($source.PSObject.Properties['Usb'] -and $source.Usb) { $lines += "USB:`n    $($source.Usb.Vendor) $($source.Usb.Mode) ($($source.Usb.Confidence) confidence) - $($source.Usb.Reason)" }
    $n.InspectorTitle.Text = $Row.Name
    $n.InspectorRisk.Text = "$($Row.Risk): $($Row.RiskReason)"
    $n.InspectorText.Text = $lines -join "`n"
    $script:ui.Inspected = $Row
    $oem = $Row.PublishedInf -match '^oem\d+\.inf$'
    $n.InspectorBackup.IsEnabled = $oem
    $n.InspectorCleanup.IsEnabled = $oem -and $Row.Risk -ne 'PROTECTED'
    $n.Inspector.Visibility = 'Visible'
    $n.InspectorColumn.Width = New-Object Windows.GridLength 340
}

function Hide-WdtInspector {
    $script:ui.Named.Inspector.Visibility = 'Collapsed'
    $script:ui.Named.InspectorColumn.Width = New-Object Windows.GridLength 0
}

# ---------------------------------------------------------------- dialogs and changes

function Show-WdtDialog {
    param([string]$Title, [string]$Body, [string]$ConfirmText, [scriptblock]$OnConfirm, [string[]]$Acknowledge = @(), [switch]$Disabled)
    $n = $script:ui.Named
    $n.DialogTitle.Text = $Title
    $n.DialogBody.Text = $Body
    $n.DialogProgress.Visibility = 'Collapsed'
    $n.DialogAcks.Children.Clear()
    $script:ui.DialogAction = $OnConfirm
    $script:ui.DialogDisabled = [bool]$Disabled
    foreach ($target in $Acknowledge) {
        $box = New-Object Windows.Controls.CheckBox
        $box.Content = "I understand the risk of changing $target"
        $box.Tag = $target
        $box.Margin = '0,4'
        $box.Add_Checked({ Update-WdtConfirm })
        $box.Add_Unchecked({ Update-WdtConfirm })
        [void]$n.DialogAcks.Children.Add($box)
    }
    $n.DialogConfirm.Content = $ConfirmText
    $n.DialogConfirm.Visibility = if ($OnConfirm) { 'Visible' } else { 'Collapsed' }
    $n.DialogCancel.Content = if ($OnConfirm) { 'Cancel' } else { 'Close' }
    $n.DialogCancel.IsEnabled = $true
    Update-WdtConfirm
    $n.Overlay.Visibility = 'Visible'
    [void]$n.DialogCancel.Focus()
}

function Update-WdtConfirm {
    $n = $script:ui.Named
    $unchecked = @($n.DialogAcks.Children | Where-Object { -not $_.IsChecked }).Count
    $n.DialogConfirm.IsEnabled = -not $script:ui.DialogDisabled -and -not $unchecked
}

function Close-WdtDialog {
    $ui = $script:ui
    if ($ui.Task -and $ui.Named.DialogProgress.Visibility -eq 'Visible') {
        $ui.Sync.Cancel = $true
        $ui.Named.DialogCancel.IsEnabled = $false
        $ui.Named.DialogCancel.Content = 'Stopping after this package...'
        return
    }
    $ui.Named.Overlay.Visibility = 'Collapsed'
}

function Show-WdtPlan {
    param([Parameter(Mandatory = $true)]$Built, [switch]$DryRun)
    if (-not $Built.Success) { Show-WdtInfo $Built.Message; return }
    $plan = $Built.Data[0]
    $script:ui.Plan = $plan
    $lines = @("Plan ID: $($plan.Id)", '', 'Exact commands:')
    foreach ($item in $plan.Items) {
        $lines += "  [$($item.Risk)] pnputil $($item.Command -join ' ')"
        $lines += "      $($item.Label) - $($item.Reason)"
    }
    if ($plan.Type -eq 'Cleanup') { $lines += @('', 'A verified recovery backup of these packages is made first. If it fails, nothing is removed.') }
    $lines += @('', 'Windows offers no guaranteed rollback for driver changes.')
    foreach ($warning in $plan.Warnings) { $lines += "Warning: $warning" }
    $blocked = -not $script:ui.Context.Elevated
    if ($blocked) { $lines += @('', 'Administrator rights are needed. Use "Restart as Administrator".') }
    $title = if ($DryRun) { "$($plan.Type): dry run, nothing will change" } else { "Confirm $($plan.Type.ToLower()) of $($plan.Items.Count) package(s)" }
    $confirm = if ($DryRun) { $null } else { { Invoke-WdtConfirmedPlan } }
    $acks = if ($DryRun) { @() } else { @($plan.Items | Where-Object Risk -ne 'SAFE' | ForEach-Object Target) }
    Show-WdtDialog -Title $title -Body ($lines -join "`n") -ConfirmText "$($plan.Type) now" -OnConfirm $confirm -Acknowledge $acks -Disabled:$blocked
    if ($plan.Type -eq 'Cleanup') { $script:ui.Named.DialogConfirm.SetResourceReference([Windows.FrameworkElement]::StyleProperty, 'Btn.Danger') }
    else { $script:ui.Named.DialogConfirm.SetResourceReference([Windows.FrameworkElement]::StyleProperty, 'Btn.Primary') }
}

function Invoke-WdtConfirmedPlan {
    $n = $script:ui.Named
    $acknowledged = [string[]]@($n.DialogAcks.Children | Where-Object IsChecked | ForEach-Object { [string]$_.Tag })
    $plan = $script:ui.Plan
    $n.DialogAcks.Children.Clear()
    $n.DialogConfirm.Visibility = 'Collapsed'
    $n.DialogCancel.Content = 'Cancel after current package'
    $n.DialogProgress.Value = 0
    $n.DialogProgress.Visibility = 'Visible'
    $n.DialogBody.Text = 'Preparing...'
    Start-WdtTask -Label "Running $($plan.Type.ToLower())..." -Arguments @{ Plan = $plan; Acknowledge = $acknowledged } -Work {
        param($context, $arguments, $sync)
        $progress = { param($index, $count, $target) $sync.Progress = "$index|$count|$target" }.GetNewClosure()
        $cancel = { $sync.Cancel }.GetNewClosure()
        Invoke-WdtPlan -Context $context -Plan $arguments.Plan -PlanId $arguments.Plan.Id -Acknowledge $arguments.Acknowledge -OnProgress $progress -CancelRequested $cancel
    } -Done {
        param($output)
        $result = @($output)[-1]
        $text = @($result.Message, '')
        foreach ($item in $result.Data) { $text += "$($item.Outcome): $($item.Command)" }
        if ($result.RebootRequired) { $text += @('', 'Restart Windows to finish.') }
        Show-WdtDialog -Title 'Result' -Body ($text -join "`n")
        $script:ui.Refresh = $true
    }
}

function Start-WdtPlanBuild([string]$Kind, [hashtable]$Arguments, [bool]$DryRun) {
    $script:ui.DryRun = $DryRun
    $Arguments.Kind = $Kind
    Start-WdtTask -Label 'Building the plan...' -Arguments $Arguments -Work {
        param($context, $a, $sync)
        switch ($a.Kind) {
            'Cleanup' { New-WdtCleanupPlan -Context $context -PublishedName $a.PublishedName }
            'Install' { New-WdtInstallPlan -Context $context -Path $a.Path -Install:$a.Install }
            'Restore' { New-WdtRestorePlan -Context $context -BackupId $a.BackupId -Folder $a.Folder -Install:$a.Install }
        }
    } -Done {
        param($output)
        Show-WdtPlan -Built (@($output)[-1]) -DryRun:$script:ui.DryRun
    }
}

function Start-WdtBackupTask([string[]]$PublishedName, [bool]$All) {
    if (-not $All -and -not $PublishedName.Count) { Show-WdtInfo 'Select at least one third-party package.'; return }
    Start-WdtTask -Label 'Backing up driver packages...' -Arguments @{ PublishedName = $PublishedName; All = $All } -Work {
        param($context, $a, $sync)
        if ($a.All) { New-WdtBackup -Context $context -All } else { New-WdtBackup -Context $context -PublishedName $a.PublishedName }
    } -Done {
        param($output)
        Show-WdtInfo (@($output)[-1]).Message
        $script:ui.Refresh = $true
    }
}

# ---------------------------------------------------------------- install, reports, CLI, settings

function Select-WdtFolder([string]$Start) {
    $dialog = New-Object Windows.Forms.FolderBrowserDialog
    if ($Start -and (Test-Path -LiteralPath $Start)) { $dialog.SelectedPath = $Start }
    if ($dialog.ShowDialog() -eq 'OK') { $dialog.SelectedPath }
}

function Start-WdtScan {
    $n = $script:ui.Named
    if (-not $n.InstallPath.Text) { Show-WdtInfo 'Choose an INF file or a folder first.'; return }
    Start-WdtTask -Label 'Scanning for INF files...' -Arguments @{ Path = $n.InstallPath.Text; Recurse = [bool]$n.InstallRecurse.IsChecked } -Work {
        param($context, $a, $sync)
        foreach ($inf in (Find-WdtInf -Path $a.Path -Recurse:$a.Recurse)) { Get-WdtInfInfo -Path $inf }
    } -Done {
        param($output)
        $devices = @()
        if ($script:ui.Data) { $devices = @($script:ui.Data.Snapshot.Devices | Where-Object Present) }
        $rows = @(foreach ($info in $output) {
                $ids = @($info.HardwareIds)
                $matching = @($devices | Where-Object { @(@($_.HardwareIds) + @($_.CompatibleIds) | Where-Object { $ids -contains $_ }).Count })
                [pscustomobject]@{
                    Selected = $false; Selectable = $true; Name = $info.Name; Path = $info.Path; Provider = $info.Provider; ClassName = $info.ClassName
                    Version = [string]$info.Version; Arch = (@($info.Architectures) -join ', '); Signature = $info.Signature
                    Matches = $matching.Count; Result = 'Not installed'; RiskReason = "Signature: $($info.Signature)"
                }
            })
        Set-WdtItems 'InstallGrid' $rows
        $script:ui.Named.InstallSummary.Text = "$($rows.Count) INF file(s) found"
    }
}

function Start-WdtReport {
    $n = $script:ui.Named
    $type = @('Inventory', 'Problems', 'Backups', 'Installs', 'Cleanup', 'Health' | Where-Object { $n["Report$_"].IsChecked })[0]
    Start-WdtTask -Label 'Writing the report...' -Arguments @{ Type = $type; Format = [string]$n.ReportFormat.SelectedItem; Out = $n.ReportPath.Text; Redact = [bool]$n.ReportRedact.IsChecked } -Work {
        param($context, $a, $sync)
        Export-WdtReport -Context $context -Type $a.Type -Format $a.Format -OutDirectory $a.Out -Redact:$a.Redact
    } -Done {
        param($output)
        $result = @($output)[-1]
        Show-WdtInfo $result.Message
        if ($result.Success) {
            $script:ui.Reports.Insert(0, [pscustomobject]@{ Time = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'); Type = ((Split-Path -Leaf $result.Data[0].Path) -split '-')[1]; Count = $result.Data[0].Count; Path = $result.Data[0].Path })
            Set-WdtItems 'ReportGrid' $script:ui.Reports
            Save-WdtReportList
        }
    }
}

function Get-WdtCliArguments {
    $n = $script:ui.Named
    $arguments = @([string]$n.CliCommand.SelectedItem)
    $arguments += @([regex]::Matches($n.CliArguments.Text, '"([^"]*)"|(\S+)') | ForEach-Object { if ($_.Groups[1].Success) { $_.Groups[1].Value } else { $_.Groups[2].Value } })
    if ($n.CliJson.IsChecked) { $arguments += '-Json' }
    [string[]]$arguments
}

function Update-WdtCliLine { $script:ui.Named.CliLine.Text = 'wdt.ps1 ' + (ConvertTo-WdtArgumentString -Arguments (Get-WdtCliArguments)) }

function Start-WdtCli {
    $script = Join-Path $script:ui.Context.AppRoot 'wdt.ps1'
    $line = '-NoProfile -ExecutionPolicy Bypass -File ' + (ConvertTo-WdtArgumentString -Arguments (@($script) + (Get-WdtCliArguments)))
    Start-WdtTask -Label 'Running command...' -Arguments @{ Line = $line } -Work {
        param($context, $a, $sync)
        $info = New-Object Diagnostics.ProcessStartInfo (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'), $a.Line
        $info.UseShellExecute = $false; $info.CreateNoWindow = $true
        $info.RedirectStandardOutput = $true; $info.RedirectStandardError = $true
        $process = [Diagnostics.Process]::Start($info)
        $errors = $process.StandardError.ReadToEndAsync()
        $text = $process.StandardOutput.ReadToEnd()
        $process.WaitForExit()
        [pscustomobject]@{ Text = $text + $errors.Result; ExitCode = $process.ExitCode }
    } -Done {
        param($output)
        $run = @($output)[-1]
        $script:ui.Named.CliOutput.AppendText("> $($script:ui.Named.CliLine.Text)`r`n$($run.Text)`r`n")
        $script:ui.Named.CliOutput.ScrollToEnd()
        $script:ui.Named.CliExit.Text = "Exit code: $($run.ExitCode)"
    }
}

function Save-WdtSetting([hashtable]$Values) {
    $result = Save-WdtUserSettings -Context $script:ui.Context -Values $Values
    if (-not $result.Success) { Show-WdtInfo $result.Message }
}

function Restart-WdtElevated {
    $app = Join-Path $script:GuiRoot 'App.ps1'
    try {
        Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$app`""
        $script:ui.Window.Close()
    } catch { Show-WdtInfo 'Administrator rights were not granted. You can keep using read-only features.' }
}

# ---------------------------------------------------------------- window

function Save-WdtScreenshot([string]$Path) {
    $root = $script:ui.Window.Content
    [Windows.Threading.Dispatcher]::CurrentDispatcher.Invoke([action] {}, [Windows.Threading.DispatcherPriority]::Background)
    $bitmap = New-Object Windows.Media.Imaging.RenderTargetBitmap ([int]$root.ActualWidth), ([int]$root.ActualHeight), 96, 96, ([Windows.Media.PixelFormats]::Pbgra32)
    $bitmap.Render($root)
    $encoder = New-Object Windows.Media.Imaging.PngBitmapEncoder
    $encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bitmap))
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $Path))
    $stream = [IO.File]::Create($Path)
    try { $encoder.Save($stream) } finally { $stream.Dispose() }
}

function Register-WdtEvents {
    $n = $script:ui.Named
    foreach ($screen in Get-WdtScreenName) {
        $n["Nav$screen"].Tag = $screen
        $n["Nav$screen"].Add_Click({ param($item) Invoke-WdtSafe { Show-WdtScreen ([string]$item.Tag) } })
    }
    $n.NavToggle.Add_Click({ Invoke-WdtSafe { Set-WdtSidebar $(if ($script:ui.Named.SidebarColumn.Width.Value -gt 100) { 'Collapsed' } else { 'Expanded' }) } })
    $n.ClearFilters.Add_Click({ Invoke-WdtSafe { Clear-WdtFilters } })
    $n.RiskFilter.Add_SelectionChanged({ Invoke-WdtSafe { if ($script:ui.Named.RiskFilter.SelectedItem) { Update-WdtView } } })
    $n.BackupTabHistory.Add_Checked({ Invoke-WdtSafe { Update-WdtEmptyState } })
    $n.BackupTabCreate.Add_Checked({ Invoke-WdtSafe { Update-WdtEmptyState } })
    $n.HealthGrid.Add_SelectionChanged({
            Invoke-WdtSafe {
                $finding = $script:ui.Named.HealthGrid.SelectedItem
                $needsDriver = $finding -and $finding.Type -in 'Missing driver', 'Device error', 'Inconsistency'
                $script:ui.Named.HealthSource.IsEnabled = [bool]$needsDriver
                $script:ui.Named.HealthInstall.IsEnabled = [bool]$needsDriver
                $script:ui.Named.HealthDetails.IsEnabled = [bool]$finding
            }
        })
    $n.HealthDetails.Add_Click({
            Invoke-WdtSafe {
                $f = $script:ui.Named.HealthGrid.SelectedItem
                Show-WdtDialog -Title "$($f.Severity): $($f.Type)" -Body (@($f.Name, '', $f.Detail, '', "Next step: $($f.Action)", '', "Target: $($f.Target)", "INF: $($f.PublishedInf)", "Problem code: $($f.ProblemCode)") -join "`n")
            }
        })
    $n.SettingSidebar.Add_SelectionChanged({ Invoke-WdtSafe { $v = [string]$script:ui.Named.SettingSidebar.SelectedItem; Set-WdtSidebar $v; Save-WdtSetting @{ sidebar = $v } } })
    $n.SettingDensity.Add_SelectionChanged({ Invoke-WdtSafe { $v = [string]$script:ui.Named.SettingDensity.SelectedItem; Set-WdtDensity $v; Save-WdtSetting @{ density = $v } } })
    $n.SearchBox.Add_TextChanged({ Invoke-WdtSafe { $script:ui.Named.SearchHint.Visibility = if ($script:ui.Named.SearchBox.Text) { 'Collapsed' } else { 'Visible' }; Update-WdtView } })
    $n.RefreshButton.Add_Click({ Invoke-WdtSafe { Update-WdtSnapshot } })
    $n.UsbRescan.Add_Click({ Invoke-WdtSafe { Update-WdtSnapshot } })
    $n.HealthRefresh.Add_Click({ Invoke-WdtSafe { Update-WdtSnapshot } })
    $n.RestartAdmin.Add_Click({
            Invoke-WdtSafe {
                $body = 'The application will close and start again with administrator rights.'
                if (Test-WdtUserWritable -Path $script:ui.Context.AppRoot) { $body += "`n`nWarning: ordinary users can change the program folder. Install under Program Files (install\Install.ps1) before running it as administrator." }
                Show-WdtDialog -Title 'Restart as Administrator' -Body $body -ConfirmText 'Restart' -OnConfirm { Restart-WdtElevated }
            }
        })
    $n.InfoClose.Add_Click({ $script:ui.Named.InfoBar.Visibility = 'Collapsed' })
    $n.DialogCancel.Add_Click({ Invoke-WdtSafe { Close-WdtDialog } })
    $n.DialogConfirm.Add_Click({ Invoke-WdtSafe { if ($script:ui.DialogAction) { & $script:ui.DialogAction } } })

    foreach ($name in 'UsbAll', 'UsbAdb', 'UsbEdl', 'UsbGeneric', 'InvAll', 'InvThird', 'InvInbox', 'InvProblem', 'CleanAll', 'CleanUnused', 'CleanSuperseded', 'CleanDisconnected') {
        $n[$name].Add_Checked({ Invoke-WdtSafe { Update-WdtView } })
    }
    foreach ($name in 'UsbVendor', 'UsbState', 'OtherCategory') { $n[$name].Add_SelectionChanged({ Invoke-WdtSafe { Update-WdtView } }) }

    foreach ($name in 'UsbGrid', 'OtherGrid', 'InventoryGrid', 'PackageGrid', 'CleanupGrid', 'BackupGrid') {
        $n[$name].Add_SelectionChanged({
                param($grid)
                Invoke-WdtSafe { if ($grid.SelectedItems.Count -eq 1) { Show-WdtInspector $grid.SelectedItem } else { Hide-WdtInspector } }
            })
        $n[$name].AddHandler([Windows.Controls.Primitives.ToggleButton]::ClickEvent, [Windows.RoutedEventHandler] { Invoke-WdtSafe { Update-WdtSelectionText } })
    }

    $n.KpiPackages.Add_Click({ Invoke-WdtSafe { Show-WdtScreen 'Inventory'; $script:ui.Named.InvThird.IsChecked = $true } })
    $n.KpiDevices.Add_Click({ Invoke-WdtSafe { Show-WdtScreen 'Inventory'; $script:ui.Named.InvAll.IsChecked = $true } })
    $n.KpiProblems.Add_Click({ Invoke-WdtSafe { Show-WdtScreen 'Health' } })
    $n.KpiUnused.Add_Click({ Invoke-WdtSafe { Show-WdtScreen 'Cleanup' } })
    $n.QuickBackup.Add_Click({ Invoke-WdtSafe { Show-WdtScreen 'Backup' } })
    $n.QuickHealth.Add_Click({ Invoke-WdtSafe { Show-WdtScreen 'Health' } })
    $n.QuickInstall.Add_Click({ Invoke-WdtSafe { Show-WdtScreen 'Install' } })
    $n.OpenLogs.Add_Click({ Invoke-WdtSafe { [void][IO.Directory]::CreateDirectory($script:ui.Context.LogDirectory); Start-Process explorer.exe "`"$($script:ui.Context.LogDirectory)`"" } })
    $n.SettingLogs.Add_Click({ Invoke-WdtSafe { [void][IO.Directory]::CreateDirectory($script:ui.Context.LogDirectory); Start-Process explorer.exe "`"$($script:ui.Context.LogDirectory)`"" } })

    $n.UsbExport.Add_Click({ Invoke-WdtSafe { Start-WdtBackupTask (Get-WdtPackageName (Get-WdtSelectedRows 'Usb')) $false } })
    $n.OtherExport.Add_Click({ Invoke-WdtSafe { Start-WdtBackupTask (Get-WdtPackageName (Get-WdtSelectedRows 'Other')) $false } })
    $n.UsbSupport.Add_Click({ Invoke-WdtSafe { Show-WdtScreen 'Online' } })

    $n.BackupTabCreate.Add_Checked({ $script:ui.Named.BackupCreate.Visibility = 'Visible'; $script:ui.Named.BackupHistory.Visibility = 'Collapsed' })
    $n.BackupTabHistory.Add_Checked({ $script:ui.Named.BackupCreate.Visibility = 'Collapsed'; $script:ui.Named.BackupHistory.Visibility = 'Visible' })
    $n.BackupAll.Add_Checked({ Invoke-WdtSafe { $script:ui.Named.BackupGrid.IsEnabled = $false; Update-WdtSelectionText } })
    $n.BackupSelected.Add_Checked({ Invoke-WdtSafe { $script:ui.Named.BackupGrid.IsEnabled = $true; Update-WdtSelectionText } })
    $n.BackupBrowse.Add_Click({
            Invoke-WdtSafe {
                $folder = Select-WdtFolder $script:ui.Context.BackupRoot
                if ($folder) { $script:ui.Context.BackupRoot = $folder; Save-WdtSetting @{ backupRoot = $folder }; Update-WdtSnapshot }
            }
        })
    $n.SettingBrowse.Add_Click({
            Invoke-WdtSafe {
                $folder = Select-WdtFolder $script:ui.Context.BackupRoot
                if ($folder) { $script:ui.Context.BackupRoot = $folder; $script:ui.Named.SettingBackup.Text = $folder; Save-WdtSetting @{ backupRoot = $folder }; Update-WdtSnapshot }
            }
        })
    $n.BackupCreateButton.Add_Click({ Invoke-WdtSafe { Start-WdtBackupTask (Get-WdtPackageName (Get-WdtSelectedRows 'Backup')) ([bool]$script:ui.Named.BackupAll.IsChecked) } })
    $n.HistoryGrid.Add_SelectionChanged({ param($grid) Invoke-WdtSafe { if ($grid.SelectedItem) { Set-WdtItems 'ManifestGrid' $grid.SelectedItem.Packages } else { Set-WdtItems 'ManifestGrid' @() } } })
    $n.BackupVerify.Add_Click({
            Invoke-WdtSafe {
                $backup = $script:ui.Named.HistoryGrid.SelectedItem
                if (-not $backup) { Show-WdtInfo 'Select a backup first.'; return }
                Start-WdtTask -Label 'Verifying backup...' -Arguments @{ Path = $backup.Path } -Work { param($context, $a, $sync) Test-WdtBackup -Path $a.Path } -Done {
                    param($output)
                    $result = @($output)[-1]
                    Show-WdtDialog -Title 'Integrity check' -Body (@($result.Message) + @($result.Data[0].Problems) -join "`n")
                }
            }
        })
    $n.BackupRestore.Add_Click({
            Invoke-WdtSafe {
                $backup = $script:ui.Named.HistoryGrid.SelectedItem
                if (-not $backup) { Show-WdtInfo 'Select a backup first.'; return }
                $folders = [string[]]@($script:ui.Named.ManifestGrid.SelectedItems | ForEach-Object folder)
                Start-WdtPlanBuild 'Restore' @{ BackupId = $backup.Id; Folder = $folders; Install = [bool]$script:ui.Named.RestoreInstall.IsChecked } $false
            }
        })
    $n.BackupOpen.Add_Click({ Invoke-WdtSafe { $b = $script:ui.Named.HistoryGrid.SelectedItem; if ($b) { Start-Process explorer.exe "`"$($b.Path)`"" } } })

    $n.InstallBrowseFile.Add_Click({
            Invoke-WdtSafe {
                $dialog = New-Object Microsoft.Win32.OpenFileDialog
                $dialog.Filter = 'Driver setup information (*.inf)|*.inf'
                if ($dialog.ShowDialog()) { $script:ui.Named.InstallPath.Text = $dialog.FileName; Start-WdtScan }
            }
        })
    $n.InstallBrowseFolder.Add_Click({ Invoke-WdtSafe { $folder = Select-WdtFolder ''; if ($folder) { $script:ui.Named.InstallPath.Text = $folder; Start-WdtScan } } })
    $n.InstallScan.Add_Click({ Invoke-WdtSafe { Start-WdtScan } })
    $n.InstallPreview.Add_Click({
            Invoke-WdtSafe {
                $paths = [string[]]@(Get-WdtSelectedRows 'Install' | ForEach-Object Path)
                if (-not $paths.Count) { Show-WdtInfo 'Select at least one INF file.'; return }
                Start-WdtPlanBuild 'Install' @{ Path = $paths; Install = [bool]$script:ui.Named.InstallNow.IsChecked } $false
            }
        })

    foreach ($pair in @(@('CleanupDryRun', $true), @('CleanupBuild', $false))) {
        $n[$pair[0]].Tag = $pair[1]
        $n[$pair[0]].Add_Click({
                param($button)
                Invoke-WdtSafe {
                    $names = [string[]](Get-WdtPackageName ($script:ui.Rows.Cleanup | Where-Object Selected))
                    if (-not $names.Count) { Show-WdtInfo 'Select at least one package.'; return }
                    Start-WdtPlanBuild 'Cleanup' @{ PublishedName = $names } ([bool]$button.Tag)
                }
            })
    }

    $n.HealthSource.Add_Click({ Invoke-WdtSafe { Show-WdtScreen 'Online' } })
    $n.HealthInstall.Add_Click({ Invoke-WdtSafe { Show-WdtScreen 'Install' } })
    $n.OnlineSearch.Add_TextChanged({ Invoke-WdtSafe { Update-WdtOnline } })
    $n.OnlineCategory.Add_SelectionChanged({ Invoke-WdtSafe { Update-WdtOnline } })

    $n.ReportBrowse.Add_Click({ Invoke-WdtSafe { $folder = Select-WdtFolder $script:ui.Named.ReportPath.Text; if ($folder) { $script:ui.Named.ReportPath.Text = $folder } } })
    $n.ReportGenerate.Add_Click({ Invoke-WdtSafe { Start-WdtReport } })
    $n.ReportOpenFolder.Add_Click({ Invoke-WdtSafe { $p = $script:ui.Named.ReportPath.Text; if (Test-Path -LiteralPath $p) { Start-Process explorer.exe "`"$p`"" } } })

    $n.CliCommand.Add_SelectionChanged({ Invoke-WdtSafe { Update-WdtCliLine } })
    $n.CliArguments.Add_TextChanged({ Invoke-WdtSafe { Update-WdtCliLine } })
    $n.CliJson.Add_Click({ Invoke-WdtSafe { Update-WdtCliLine } })
    $n.CliRun.Add_Click({ Invoke-WdtSafe { Start-WdtCli } })
    $n.CliClear.Add_Click({ $script:ui.Named.CliOutput.Clear(); $script:ui.Named.CliExit.Text = '' })
    $n.CliCopy.Add_Click({ Invoke-WdtSafe { if ($script:ui.Named.CliOutput.Text) { [Windows.Clipboard]::SetText($script:ui.Named.CliOutput.Text) } } })

    $n.InspectorCopy.Add_Click({ Invoke-WdtSafe { [Windows.Clipboard]::SetText($script:ui.Named.InspectorText.Text) } })
    $n.InspectorBackup.Add_Click({ Invoke-WdtSafe { Start-WdtBackupTask ([string[]]@($script:ui.Inspected.PublishedInf)) $false } })
    $n.InspectorCleanup.Add_Click({ Invoke-WdtSafe { Start-WdtPlanBuild 'Cleanup' @{ PublishedName = [string[]]@($script:ui.Inspected.PublishedInf) } $true } })
    $n.InspectorOnline.Add_Click({ Invoke-WdtSafe { Show-WdtScreen 'Online' } })

    $n.SettingTheme.Add_SelectionChanged({ Invoke-WdtSafe { $theme = [string]$script:ui.Named.SettingTheme.SelectedItem; Set-WdtTheme -Name $theme; Save-WdtSetting @{ theme = $theme } } })
    $n.SettingRedact.Add_Click({ Invoke-WdtSafe { $value = [bool]$script:ui.Named.SettingRedact.IsChecked; $script:ui.Named.ReportRedact.IsChecked = $value; Save-WdtSetting @{ redactSerials = $value } } })

    $script:ui.Window.Add_PreviewKeyDown({ param($window, $e) Invoke-WdtSafe { Invoke-WdtKey $e } })
}

function Invoke-WdtKey($e) {
    $ui = $script:ui
    $ctrl = ([Windows.Input.Keyboard]::Modifiers -band [Windows.Input.ModifierKeys]::Control) -ne 0
    $key = [string]$e.Key
    $inText = [Windows.Input.Keyboard]::FocusedElement -is [Windows.Controls.TextBox]
    if ($key -eq 'Escape') {
        if ($ui.Named.Overlay.Visibility -eq 'Visible') { if (-not $ui.Task) { Close-WdtDialog } } else { Hide-WdtInspector }
        $e.Handled = $true; return
    }
    # A dialog is modal: no shortcuts behind it.
    if ($ui.Named.Overlay.Visibility -eq 'Visible') { return }
    if ($key -eq 'F5') { Update-WdtSnapshot; $e.Handled = $true }
    elseif ($ctrl -and $key -eq 'F') { [void]$ui.Named.SearchBox.Focus(); $e.Handled = $true }
    elseif ($ctrl -and $key -eq 'A' -and -not $inText) { Select-WdtAllRows; $e.Handled = $true }
    elseif ($ctrl -and $key -eq 'OemComma') { Show-WdtScreen 'Settings'; $e.Handled = $true }
    elseif ($ctrl -and $key -in 'OemTilde', 'Oem3') { Show-WdtScreen 'Cli'; $e.Handled = $true }
    elseif ($ctrl -and $key -match '^D(\d)$') {
        $index = [int]$Matches[1]; if ($index -eq 0) { $index = 10 }
        Show-WdtScreen (Get-WdtScreenName)[$index - 1]; $e.Handled = $true
    } elseif ($key -eq 'Space' -and -not $inText) {
        $grid = Get-WdtActiveGrid
        if ($grid -and $grid.IsKeyboardFocusWithin) {
            foreach ($row in $grid.SelectedItems) { if ($row.PSObject.Properties['Selectable'] -and $row.Selectable) { $row.Selected = -not $row.Selected } }
            $grid.CommitEdit() | Out-Null
            $grid.Items.Refresh()
            Update-WdtSelectionText
            $e.Handled = $true
        }
    }
}

function New-WdtGui {
    <# Builds the window. -Synchronous runs engine work inline; tests use it with a fake context. #>
    param($Context, [switch]$Synchronous)
    if (-not $Context) { $Context = New-WdtContext }
    if (-not [Windows.Application]::Current) { $app = New-Object Windows.Application; $app.ShutdownMode = 'OnExplicitShutdown' }
    $resources = [Windows.Application]::Current.Resources.MergedDictionaries
    $resources.Clear()
    $resources.Add((Read-WdtXaml 'Themes\LightTheme.xaml').Element)
    $resources.Add((Read-WdtXaml 'Themes\Controls.xaml').Element)

    $main = Read-WdtXaml 'MainWindow.xaml'
    $script:ui = @{
        Window = $main.Element; Context = $Context; Synchronous = [bool]$Synchronous; Named = @{}; Views = @{}
        Errors = New-Object Collections.ArrayList; Reports = New-Object Collections.ArrayList
        Data = $null; Rows = $null; WarnedUnfinished = $false; Task = $null; Screen = 'Dashboard'; Refresh = $false
    }
    foreach ($name in $main.Names) { $script:ui.Named[$name] = $main.Element.FindName($name) }
    foreach ($screen in Get-WdtScreenName) {
        $view = Read-WdtXaml "Views\$($screen)View.xaml"
        $script:ui.Views[$screen] = $view.Element
        foreach ($name in $view.Names) { $script:ui.Named[$name] = $view.Element.FindName($name) }
    }
    $n = $script:ui.Named

    Set-WdtChoice 'UsbState' @('Any state', 'Active', 'Disconnected')
    Set-WdtChoice 'OnlineCategory' @('All categories', 'Windows Update First', 'PC Manufacturers', 'Chipset & GPU', 'Network & Audio', 'Android OEMs')
    Set-WdtChoice 'ReportFormat' @('Csv', 'Json', 'Txt')
    Set-WdtChoice 'CliCommand' @('inventory', 'usb', 'other', 'backup', 'restore', 'install', 'cleanup', 'health', 'report')
    Set-WdtChoice 'SettingTheme' @('System', 'Light', 'Dark')
    $n.SettingTheme.SelectedItem = $Context.Config.theme
    Set-WdtChoice 'SettingSidebar' @('Expanded', 'Collapsed')
    Set-WdtChoice 'SettingDensity' @('Comfortable', 'Compact')
    $n.SettingSidebar.SelectedItem = $Context.Config.sidebar
    $n.SettingDensity.SelectedItem = $Context.Config.density
    $n.SettingBackup.Text = $Context.BackupRoot
    $n.SettingRedact.IsChecked = [bool]$Context.Config.redactSerials
    $n.ReportRedact.IsChecked = $true
    $n.ReportPath.Text = Join-Path $Context.DataRoot 'Reports'

    if ($Context.Elevated) {
        $n.ElevationText.Text = 'ADMINISTRATOR'
        $n.ElevationPill.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, 'Brush.Info.Bg')
        $n.ElevationText.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, 'Brush.Info.Fg')
        $n.RestartAdmin.Visibility = 'Collapsed'
    } else { $n.ElevationText.Text = 'STANDARD USER' }

    $script:ui.Timer = New-Object Windows.Threading.DispatcherTimer
    $script:ui.Timer.Interval = [TimeSpan]::FromMilliseconds(100)
    $script:ui.Timer.Add_Tick({
            Invoke-WdtSafe {
                Watch-WdtTask
                if ($script:ui.Refresh -and -not $script:ui.Task) { $script:ui.Refresh = $false; Update-WdtSnapshot }
            }
        })
    $script:ui.WatchTimer = New-Object Windows.Threading.DispatcherTimer
    $script:ui.WatchTimer.Interval = [TimeSpan]::FromSeconds(3)
    $script:ui.WatchTimer.Add_Tick({ Invoke-WdtSafe { if ($script:ui.Screen -eq 'Usb' -and -not $script:ui.Task -and $script:ui.Named.Overlay.Visibility -ne 'Visible') { Update-WdtSnapshot } } })
    $n.UsbWatch.Add_Click({ if ($script:ui.Named.UsbWatch.IsChecked) { $script:ui.WatchTimer.Start() } else { $script:ui.WatchTimer.Stop() } })

    Register-WdtEvents
    Set-WdtSidebar $Context.Config.sidebar
    Set-WdtDensity $Context.Config.density
    Restore-WdtReportList
    Set-WdtTheme -Name $Context.Config.theme
    Show-WdtScreen 'Dashboard'
    $script:ui.Timer.Stop()
    $script:ui
}
