BeforeAll {
    Import-Module 'C:\Program Files (x86)\Universal\Modules\Universal\Devolutions.PowerShellUniversal.psd1' -ErrorAction Stop
    $root = Join-Path $PSScriptRoot '..\src\PowerShellUniversal.Apps.ButcherShop'
    . (Join-Path $root 'functions\public\Settings.ps1')
    function Get-PageContent {
        param([string]$Path)
        $tokens=$null; $errors=$null
        $ast=[Management.Automation.Language.Parser]::ParseFile($Path,[ref]$tokens,[ref]$errors)
        if($errors.Count) { throw ($errors | Out-String) }
        $content=$ast.Find({param($node) $node -is [Management.Automation.Language.ScriptBlockExpressionAst]},$true)
        [scriptblock]::Create($content.ScriptBlock.Extent.Text.TrimStart('{').TrimEnd('}'))
    }
}
Describe 'Gundy Ridge Farms app branding' {
    AfterEach { Remove-Variable Roles -Scope Global -ErrorAction SilentlyContinue }
    It 'renders the actual homepage components with working app links and accessible logo' {
        $global:Roles=@('Customer')
        $render=Get-PageContent (Join-Path $root 'dashboards\ButcherShop\pages\homepage.ps1')
        $json=& $render | ConvertTo-Json -Depth 60
        $json | Should -Match '/butchershop/images/GRF-CustomMeats-Dark.svg'
        $json | Should -Match 'Gundy Ridge Farms Custom Meats'
        $json | Should -Match '/butchershop/book'
        $json | Should -Not -Match '/butchershop/calendar'
        $json | Should -Not -Match 'Open Slot Admin'
        $json | Should -Match 'Proudly partnering with'
        $json | Should -Match "Don's Custom Meats"
        $json | Should -Match 'Waynesburg'
        $json | Should -Match "McConnell's Farm Market"
        $json | Should -Match 'Richmond'
        $json | Should -Not -Match 'grf-facts'
        $json | Should -Match 'Faithfully raised\. Gratefully shared\.'
        $json | Should -Match 'Serving others through good stewardship'
        $json | Should -Match '1 Peter 4:10'
        $json | Should -Not -Match 'From our farm, to your freezer|From booking to your freezer'
        $json | Should -Match '/butchershop/cuts'
        $json | Should -Match 'Know your cuts'
        $json | Should -Match '123 Example Farm Lane, Sampletown, OH 00000'
        $json | Should -Match 'tel:\+12025550142'
        $json | Should -Match 'mailto:hello@example.com'
    }
    It 'shows the staff shortcut only to shop staff and administrators' {
        $render=Get-PageContent (Join-Path $root 'dashboards\ButcherShop\pages\homepage.ps1')
        foreach($role in @('ButcherShop','Administrator')) {
            $global:Roles=@($role)
            $json = & $render | ConvertTo-Json -Depth 60
            $json | Should -Match 'Open Slot Admin'
            $json | Should -Match '/butchershop/calendar'
        }
    }
    It 'retains Administrator protection for the header gear alongside the shared logo' {
        $source=Get-Content (Join-Path $root 'dashboards\ButcherShop\ButcherShop.ps1') -Raw
        $source | Should -Match 'HeaderContent'
        $source | Should -Match "New-UDProtect -Role Administrator"
        $source | Should -Match 'butchershop-settings'
        $source | Should -Match '/butchershop/images/GRF-CustomMeats-Dark.svg'
        $source | Should -Match 'href = ''/butchershop'''
        $tokens=$null; $errors=$null
        $ast=[Management.Automation.Language.Parser]::ParseInput($source,[ref]$tokens,[ref]$errors)
        $header=$ast.FindAll({param($node) $node -is [Management.Automation.Language.HashtableAst]},$true) |
            ForEach-Object {$_.KeyValuePairs} |
            Where-Object {$_.Item1.Extent.Text -eq 'HeaderContent'} |
            Select-Object -First 1
        $render=[scriptblock]::Create($header.Item2.Extent.Text.TrimStart('{').TrimEnd('}'))
        $global:Roles=@('Administrator')
        $ui=& $render
        $button=$ui | Where-Object id -eq 'butchershop-settings'
        $button.aria['aria-label'] | Should -Be 'App settings'
        $global:Roles=@('Customer')
        @(& $render | Where-Object id -eq 'butchershop-settings').Count | Should -Be 0
    }
    It 'registers Home at the app root without a Home suffix' {
        . (Join-Path $root 'dashboards\ButcherShop\pages\homepage.ps1')
        $homepage.url | Should -Be '/'
        $source = Get-Content (Join-Path $root 'dashboards\ButcherShop\ButcherShop.ps1') -Raw
        $source | Should -Match "Invoke-UDRedirect -Url '/'"
        $source | Should -Not -Match "Invoke-UDRedirect -Url '/butchershop'"
        $source | Should -Not -Match '/butchershop/Home|/Home'
    }
    It 'keeps booking logic and controls while adding a matching brand panel' {
        $source=Get-Content (Join-Path $root 'dashboards\ButcherShop\pages\book.ps1') -Raw
        $source | Should -Match 'grf-booking-brand'
        $source | Should -Match 'New-BSBooking'
        $source | Should -Match 'Send-BSOrderConfirmation'
        $source | Should -Match "Id\s+= 'firstName'"
        $tokens=$null; $errors=$null
        $null=[Management.Automation.Language.Parser]::ParseInput($source,[ref]$tokens,[ref]$errors)
        $errors.Count | Should -Be 0
    }
    It 'uses a green light and dark theme through the installed PSU app serializer' {
        $theme = Import-PowerShellDataFile -Path (Join-Path $root 'dashboards\ButcherShop\theme.psd1')
        $theme.light.palette.primary.main | Should -Be '#436b22'
        $theme.dark.palette.primary.main | Should -Be '#91c63d'
        $theme.light.palette.background.paper | Should -Be '#ffffff'
        $theme.dark.palette.background.paper | Should -Be '#1c281f'
        $theme.components.MuiButton.styleOverrides.root.textTransform | Should -Be 'none'
        $homepage = New-UDPage -Name Home -Content {}
        $book = New-UDPage -Name Book -Content {}
        $calendar = New-UDPage -Name Calendar -Content {}
        $cutorder = New-UDPage -Name Cutorder -Content {}
        $slotadmin = New-UDPage -Name Slots -Content {}
        $settings = New-UDPage -Name Settings -Content {}
        $nativeApp = (Get-Command New-UDApp).ScriptBlock
        Mock New-UDApp { & $nativeApp -Title $Title -Theme $Theme -Content {} }
        $app = & (Join-Path $root 'dashboards\ButcherShop\ButcherShop.ps1')
        $serializedTheme = $app.theme | ConvertFrom-Json
        $serializedTheme.light.styleOverrides.MuiButton.root.textTransform | Should -Be 'none'
        $serializedTheme.dark.styleOverrides.MuiCssBaseline.'.grf-hero'.display | Should -Be 'grid'
        $serializedTheme.light.styleOverrides.MuiCssBaseline.'.grf-hero-logo'.maxWidth | Should -Be '460px'
        foreach ($variant in @('light','dark')) {
            $serializedTheme.$variant.styleOverrides.MuiCssBaseline.'#butchershop-settings'.color | Should -Be '#edf4e8'
            $serializedTheme.$variant.styleOverrides.MuiCssBaseline.'#butchershop-settings:hover'.color | Should -Be '#b2d978'
        }
        $serializedTheme.light.components | Should -BeNullOrEmpty
        $json = $app.theme
        $json | Should -Match '"MuiCssBaseline":\s*\{'
        $json | Should -Not -Match '"MuiCssBaseline":\s*\['
        ($app | ConvertTo-Json -Depth 40) | Should -Match '#436b22'
        ($app | ConvertTo-Json -Depth 40) | Should -Match '#91c63d'
        (Get-Content (Join-Path $root 'dashboards\ButcherShop\ButcherShop.ps1') -Raw) | Should -Match 'Import-PowerShellDataFile -Path \(Join-Path \$PSScriptRoot ''theme.psd1''\)'
    }
    It 'centralizes page CSS in data-only global theme overrides with ordered breakpoints' {
        $theme = Import-PowerShellDataFile -Path (Join-Path $root 'dashboards\ButcherShop\theme.psd1')
        $styles = $theme.components.MuiCssBaseline.styleOverrides
        $styles.Count | Should -Be 5
        $styles[0]['.grf-home'].maxWidth | Should -Be '1240px'
        $styles[0]['.grf-partners'].borderTop | Should -Be '1px solid #4c6144'
        $styles[0]['.bs-settings'].maxWidth | Should -Be '1080px'
        $styles[0]['.bs-scheduling'].maxWidth | Should -Be '1440px'
        $styles[1].ContainsKey('@media (max-width: 800px)') | Should -BeTrue
        $styles[2].ContainsKey('@media (max-width: 700px)') | Should -BeTrue
        $styles[3].ContainsKey('@media (max-width: 650px)') | Should -BeTrue
        $styles[4].ContainsKey('@media (max-width: 600px)') | Should -BeTrue
        foreach($page in @('homepage','book','settings','slotadmin')) {
            $source = Get-Content (Join-Path $root "dashboards\ButcherShop\pages\$page.ps1") -Raw
            $source | Should -Not -Match 'New-UDElement -Tag style|New-UDStyle|@media'
        }
    }
}
