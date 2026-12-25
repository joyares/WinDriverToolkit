BeforeAll {
    $script:repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
    function Invoke-Script([string]$Path, [string[]]$Arguments) {
        $output = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Path @Arguments 2>&1
        [pscustomobject]@{ Code = $LASTEXITCODE; Text = ($output -join "`n") }
    }
    $script:dist = Join-Path $TestDrive 'dist'
    $script:build = Invoke-Script (Join-Path $repo 'build\New-Package.ps1') @('-OutDirectory', $dist)
    $script:zip = Get-ChildItem $dist -Filter *.zip -ErrorAction SilentlyContinue | Select-Object -First 1
    $script:unzipped = Join-Path $TestDrive 'unzipped'
    if ($zip) { Expand-Archive $zip.FullName $unzipped }
}

Describe 'Package' {
    It 'builds a zip with a matching SHA-256 file' {
        $build.Code | Should -Be 0 -Because $build.Text
        $recorded = (Get-Content "$($zip.FullName).sha256") -split ' '
        $recorded[0] | Should -Be (Get-FileHash $zip.FullName -Algorithm SHA256).Hash
    }
    It 'contains the application and no tests, logs or backups' {
        foreach ($f in 'wdt.ps1', 'README.md', 'src\Gui\App.ps1', 'src\WDT\WDT.psd1', 'config\sources.json', 'install\Install.ps1', 'install\Setup.ps1', 'Setup.cmd', 'Start.cmd', 'LICENSE', 'docs\CLI_Reference.md') {
            Join-Path $unzipped $f | Should -Exist
        }
        foreach ($f in 'tests', 'TestResults', 'design', '.git') { Join-Path $unzipped $f | Should -Not -Exist }
    }
    It 'ships only the user documents' {
        (Get-ChildItem (Join-Path $unzipped 'docs') -Name | Sort-Object) -join ',' | Should -Be 'CLI_Reference.md,Driver_Management.md'
    }
    It 'mentions no development machine and no document it does not ship' {
        $shipped = (Get-ChildItem $unzipped -Recurse -Filter *.md).Name
        foreach ($doc in Get-ChildItem $unzipped -Recurse -Filter *.md) {
            $text = Get-Content $doc.FullName -Raw
            $text | Should -Not -Match 'development PC|Surface Laptop|10\.0\.26300' -Because $doc.Name
            foreach ($m in [regex]::Matches($text, '[A-Za-z_]+\.md')) { $shipped | Should -Contain $m.Value -Because "$($doc.Name) points to it" }
        }
    }
}

Describe 'Double-click launchers' {
    BeforeAll {
        # ProcessStartInfo passes the command line untouched, as Explorer does on a double-click.
        function Invoke-Cmd([string]$Path, [string]$Rest) {
            $start = New-Object Diagnostics.ProcessStartInfo $env:ComSpec, "/d /c `"`"$Path`" $Rest`""
            $start.UseShellExecute = $false
            $start.RedirectStandardOutput = $true
            $start.RedirectStandardInput = $true
            $process = [Diagnostics.Process]::Start($start)
            $process.StandardInput.Close()
            $text = $process.StandardOutput.ReadToEnd()
            $process.WaitForExit()
            [pscustomobject]@{ Code = $process.ExitCode; Text = $text }
        }
    }
    It 'sets up from a folder whose name has spaces, an apostrophe and an ampersand' {
        $odd = Join-Path $TestDrive "Tom's & Co beta"
        Expand-Archive $zip.FullName $odd
        $to = Join-Path $TestDrive 'Set Up\WinDriverToolkit'
        $r = Invoke-Cmd (Join-Path $odd 'Setup.cmd') "-NoElevate -NoPause -NoShortcut -Destination `"$to`""
        $r.Code | Should -Be 0 -Because $r.Text
        Join-Path $to 'src\Gui\App.ps1' | Should -Exist
    }
    It 'passes on the installer exit code' {
        $other = Join-Path $TestDrive 'taken'
        New-Item -ItemType Directory $other | Out-Null
        Set-Content (Join-Path $other 'mine.txt') 'x'
        (Invoke-Cmd (Join-Path $unzipped 'Setup.cmd') "-NoElevate -NoPause -NoShortcut -Destination `"$other`"").Code | Should -Be 5
    }
    It '<name> asks to unzip first when the other files are missing' -ForEach @(@{ name = 'Setup.cmd' }, @{ name = 'Start.cmd' }) {
        $alone = Join-Path $TestDrive "alone-$name"
        New-Item -ItemType Directory $alone | Out-Null
        Copy-Item (Join-Path $unzipped $name) $alone
        $r = Invoke-Cmd (Join-Path $alone $name) ''
        $r.Code | Should -Be 1
        $r.Text | Should -BeLike '*Unzip*'
    }
}

Describe 'Install and uninstall' {
    BeforeAll {
        $script:target = Join-Path $TestDrive 'Program Folder\WinDriverToolkit'
        $script:installed = Invoke-Script (Join-Path $unzipped 'install\Install.ps1') @('-Destination', $target, '-NoShortcut')
    }
    It 'installs a working copy' {
        $installed.Code | Should -Be 0 -Because $installed.Text
        Join-Path $target 'LICENSE' | Should -Exist
        (Invoke-Script (Join-Path $target 'wdt.ps1') @('-Help')).Code | Should -Be 0
    }
    It 'refuses a folder that already holds other files' {
        $other = Join-Path $TestDrive 'other'
        New-Item -ItemType Directory $other | Out-Null
        Set-Content (Join-Path $other 'mine.txt') 'x'
        (Invoke-Script (Join-Path $unzipped 'install\Install.ps1') @('-Destination', $other, '-NoShortcut')).Code | Should -Be 5
    }
    It 'will not install as administrator into a folder that others control' {
        $r = Invoke-Script (Join-Path $unzipped 'install\Install.ps1') @('-Destination', $target, '-NoShortcut', '-AssumeElevated')
        $r.Code | Should -Be 5 -Because $r.Text
    }
    It 'installs as administrator only under Program Files' {
        $new = Join-Path $TestDrive 'not there yet'
        $r = Invoke-Script (Join-Path $unzipped 'install\Install.ps1') @('-Destination', $new, '-NoShortcut', '-AssumeElevated')
        $r.Code | Should -Be 5 -Because $r.Text
        $new | Should -Not -Exist
    }
    It 'installs as administrator only into a folder directly under Program Files' {
        $deep = Join-Path $env:ProgramFiles 'Wdt-Test-Vendor\WinDriverToolkit'
        $r = Invoke-Script (Join-Path $unzipped 'install\Install.ps1') @('-Destination', $deep, '-NoShortcut', '-AssumeElevated')
        $r.Code | Should -Be 5 -Because $r.Text
    }
    It 'uninstalls only what it installed' {
        Set-Content (Join-Path $target 'my-notes.txt') 'keep'
        $r = Invoke-Script (Join-Path $target 'install\Uninstall.ps1') @('-Destination', $target)
        $r.Code | Should -Be 0 -Because $r.Text
        Join-Path $target 'wdt.ps1' | Should -Not -Exist
        Join-Path $target 'src' | Should -Not -Exist
        Join-Path $target 'my-notes.txt' | Should -Exist
    }
    It 'refuses to uninstall a folder it did not create' {
        (Invoke-Script (Join-Path $unzipped 'install\Uninstall.ps1') @('-Destination', (Join-Path $TestDrive 'other'))).Code | Should -Be 4
        Join-Path $TestDrive 'other\mine.txt' | Should -Exist
    }
}
