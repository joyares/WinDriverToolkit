#requires -Version 5.1
# Starts the WinDriver Toolkit window.
$ErrorActionPreference = 'Stop'
if ([Threading.Thread]::CurrentThread.GetApartmentState() -ne 'STA') {
    Start-Process powershell.exe -ArgumentList "-NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    return
}
try {
    . (Join-Path $PSScriptRoot 'Gui.ps1')
    $ui = New-WdtGui
    Remove-WdtOldLog -Directory $ui.Context.LogDirectory -RetentionDays $ui.Context.Config.logRetentionDays
    $ui.Window.Add_ContentRendered({ Invoke-WdtSafe { Update-WdtSnapshot } })
    [void]$ui.Window.ShowDialog()
} catch {
    Add-Type -AssemblyName PresentationFramework
    [void][Windows.MessageBox]::Show("WinDriver Toolkit could not start.`n`n$($_.Exception.Message)", 'WinDriver Toolkit', 'OK', 'Error')
    exit 1
}
