Describe 'GUI smoke test (<_>)' -ForEach 'Light', 'Dark' {
    BeforeAll {
        $root = Join-Path $TestDrive $_
        $output = & powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'Smoke.ps1') -Root $root -Theme $_ 2>&1
        $script:exit = $LASTEXITCODE
        $script:text = $output -join "`n"
        $script:result = $null
        if ($exit -eq 0) { $script:result = $script:text | ConvertFrom-Json }
    }
    It 'builds every screen without errors' {
        $exit | Should -Be 0 -Because $text
        @($result.errors).Count | Should -Be 0 -Because ($result.errors -join '; ')
        @($result.counts.PSObject.Properties).Count | Should -Be 12
    }
    It 'fills the tables from the snapshot' {
        $result.counts.Inventory | Should -Be 10
        $result.counts.Usb | Should -Be 2
        $result.counts.Health | Should -BeGreaterThan 0
        $result.counts.Online | Should -BeGreaterOrEqual 14
    }
    It 'skips protected rows on Select All' {
        $result.selected | Should -BeGreaterThan 0
        $result.selectedProtected | Should -Be 0
    }
    It 'gates confirmation on every CAUTION acknowledgement and changes nothing' {
        $result.confirmBeforeAck | Should -BeFalse
        $result.confirmAfterAck | Should -BeTrue
        $result.preview | Should -BeLike '*pnputil /delete-driver oem1.inf*'
        $result.changes | Should -Be 0
    }
    It 'runs exactly the confirmed commands and shows the result' {
        @($result.run.commands) | Should -Be @('/delete-driver oem1.inf', '/delete-driver oem10.inf')
        $result.run.title | Should -Be 'Result'
        $result.run.body | Should -BeLike '*Recovery backup:*'
    }
    It 'backs up the selected package and writes a report' {
        $result.backupMessage | Should -BeLike 'Backed up 1 package*'
        $result.reports | Should -Be 1
    }
    It 'warns about an operation that never finished' {
        $result.startNotice | Should -BeLike '*did not finish*'
    }
    It 'filters by risk on table screens only' {
        $result.design.filterShown | Should -Be 'Visible'
        $result.design.filterOnDashboard | Should -Be 'Collapsed'
        $result.design.filtered | Should -BeGreaterThan 0
        $result.design.cautionOnly | Should -Be 0
    }
    It 'explains an empty table and can clear the filters' {
        $result.design.emptyFiltered | Should -Be 'No drivers match your current search or filter.'
        $result.design.afterClear | Should -Be 10
        $result.design.emptyAfterClear | Should -Be ''
        $result.design.healthEmpty | Should -BeLike 'No missing drivers, device errors*'
    }
    It 'applies density and sidebar settings' {
        $result.design.compactRow | Should -Be 32
        $result.design.sidebarWidth | Should -Be 56
    }
    It 'enables health actions for the selected finding' {
        $result.design.healthBefore | Should -BeFalse
        $result.design.healthMissing | Should -BeTrue
    }
    It 'remembers recent reports' { $result.design.reportsAfterRestart | Should -Be 1 }
}
