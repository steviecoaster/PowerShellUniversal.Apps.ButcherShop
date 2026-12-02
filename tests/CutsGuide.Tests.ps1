BeforeAll {
    Import-Module 'C:\Program Files (x86)\Universal\Modules\Universal\Devolutions.PowerShellUniversal.psd1' -ErrorAction Stop
    $root = Join-Path $PSScriptRoot '..\src\PowerShellUniversal.Apps.ButcherShop\dashboards\ButcherShop'
    $path = Join-Path $root 'pages\cuts.ps1'
    $tokens = $null; $errors = $null
    $ast = [Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
    if ($errors.Count) { throw ($errors | Out-String) }
    $block = $ast.Find({ param($n) $n -is [Management.Automation.Language.ScriptBlockExpressionAst] }, $true)
    $render = [scriptblock]::Create($block.ScriptBlock.Extent.Text.TrimStart('{').TrimEnd('}'))
    function Get-GuideNodes {
        param($Nodes)
        foreach ($node in $Nodes) {
            if ($null -eq $node -or $node -is [string]) { continue }
            $node
            if ($node.type -eq 'mu-card') { Get-GuideNodes $node.body.content }
            else { Get-GuideNodes $node.Content }
        }
    }
}
Describe 'Public cut-sheet education guide' {
    It 'registers an anonymous page and renders native PSU components without database work' {
        . $path
        $cuts.url | Should -Be '/cuts'
        (Get-Content $path -Raw) | Should -Not -Match '-Role|Get-Order|New-BSBooking|Send-BSOrderConfirmation|New-UDStyle|-Tag style'
        $guide = & $render
        $guide.Tag | Should -Be 'article'
        $guide.Attributes.className | Should -Be 'grf-guide'
        @($guide.Content).Count | Should -Be 8
        $nodes = @(Get-GuideNodes $guide)
        @($nodes | Where-Object type -eq 'mu-card').Count | Should -Be 12
        @($nodes | Where-Object Tag -eq 'h3').Count | Should -Be 12
    }
    It 'renders distinct beef and hog decisions, portion tradeoffs, and a complete checklist' {
        $nodes = @(Get-GuideNodes (& $render))
        foreach ($id in @('beef', 'hog', 'thickness', 'menu', 'checklist')) {
            @($nodes | Where-Object { $_.Attributes.id -eq $id }).Count | Should -Be 1
            @($nodes | Where-Object { $_.Attributes.href -eq "#$id" }).Count | Should -Be 1
        }
        $json = & $render | ConvertTo-Json -Depth 60
        foreach ($term in @('T-bones', 'ribeye', 'fresh side', 'sausage', 'fewer steaks', 'steaks per package', '145 F', '160 F', '3-minute rest', 'USDA Prime', 'Wagyu', 'pre-cooking weight', 'Natural does not', 'private email link')) {
            $json | Should -Match ([regex]::Escape($term))
        }
        ($nodes | Where-Object Tag -eq 'h3' | ForEach-Object { $_.Content }) | Should -Contain 'Sausage and saved extras'
    }
    It 'provides a booking link and independent reference links' {
        $nodes = @(Get-GuideNodes (& $render))
        @($nodes | Where-Object { $_.href -eq '/butchershop/book' }).Count | Should -Be 1
        @($nodes | Where-Object { $_.Attributes.href -like 'https://*' }).Count | Should -Be 3
    }
    It 'keeps theme-aware responsive layout centralized in the data theme' {
        $theme = Import-PowerShellDataFile -Path (Join-Path $root 'theme.psd1')
        $theme.components.MuiCssBaseline.styleOverrides[0]['.grf-guide-grid'].gridTemplateColumns | Should -Be 'repeat(2, minmax(0, 1fr))'
        $theme.components.MuiCssBaseline.styleOverrides[2]['@media (max-width: 700px)']['.grf-guide-grid'].gridTemplateColumns | Should -Be '1fr'
        $theme.components.MuiCssBaseline.styleOverrides[0]['.grf-guide a'].color | Should -Be 'inherit'
        (Get-Content (Join-Path $root 'ButcherShop.ps1') -Raw) | Should -Match '\$book, \$cuts, \$calendar'
    }
}
