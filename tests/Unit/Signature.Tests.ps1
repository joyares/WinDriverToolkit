BeforeDiscovery {
    # A real third-party package from this PC's driver store: an INF next to the catalog that signs it.
    $script:package = Get-ChildItem "$env:SystemRoot\System32\DriverStore\FileRepository" -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -notmatch '^(prn|net|wdm|usb)' } |
        ForEach-Object {
            $inf = @(Get-ChildItem $_.FullName -Filter *.inf)
            $cat = @(Get-ChildItem $_.FullName -Filter *.cat)
            if ($inf.Count -eq 1 -and $cat.Count -eq 1 -and
                (Select-String -LiteralPath $inf[0].FullName -Pattern "CatalogFile.*=\s*$([regex]::Escape($cat[0].Name))" -Quiet) -and
                (Get-AuthenticodeSignature -LiteralPath $cat[0].FullName).Status -eq 'Valid') { @{ inf = $inf[0].FullName; cat = $cat[0].FullName } }
        } | Select-Object -First 1
}
BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\..\src\WDT\WDT.psd1') -Force
}

Describe 'INF signature' -Skip:(-not $package) {
    BeforeAll {
        $script:copy = Join-Path $TestDrive 'pkg'
        New-Item -ItemType Directory $copy | Out-Null
    }
    It 'is Valid when the catalog covers the INF' -TestCases @($package) {
        Copy-Item $inf, $cat $copy -Force
        (Get-WdtInfInfo -Path (Join-Path $copy (Split-Path -Leaf $inf))).Signature | Should -Be 'Valid'
    }
    It 'is not Valid when a signed catalog does not cover the INF' -TestCases @($package) {
        Copy-Item $inf, $cat $copy -Force
        $target = Join-Path $copy (Split-Path -Leaf $inf)
        Set-ItemProperty $target IsReadOnly $false
        Add-Content -LiteralPath $target '; changed'
        (Get-WdtInfInfo -Path $target).Signature | Should -Be 'Untrusted'
    }
}
