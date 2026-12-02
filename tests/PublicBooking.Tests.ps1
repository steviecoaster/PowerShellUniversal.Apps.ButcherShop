BeforeAll {
    Import-Module 'C:\Program Files (x86)\Universal\Modules\Universal\Devolutions.PowerShellUniversal.psd1'
    $root = Join-Path $PSScriptRoot '..\src\PowerShellUniversal.Apps.ButcherShop'
    . (Join-Path $root 'functions\public\Settings.ps1')
    function Get-ContentBlock {
        param([string]$Path)
        $tokens=$null; $errors=$null
        $ast=[Management.Automation.Language.Parser]::ParseFile($Path,[ref]$tokens,[ref]$errors)
        if($errors.Count){throw($errors | Out-String)}
        $node=$ast.Find({param($n) $n -is [Management.Automation.Language.ScriptBlockExpressionAst]},$true)
        [scriptblock]::Create($node.ScriptBlock.Extent.Text.TrimStart('{').TrimEnd('}'))
    }
    function Get-Order { param($OrderId) throw 'Customer must not query an order.' }
}
Describe 'Anonymous booking and protected staff access' {
    AfterEach { Remove-Variable Roles -Scope Global -ErrorAction SilentlyContinue }
    It 'registers a public app while keeping management APIs authenticated' {
        $registration=Get-Content (Join-Path $root '.universal\dashboards.ps1') -Raw
        $registration | Should -Not -Match '-Authenticated'
        $endpoints=Get-Content (Join-Path $root '.universal\endpoints.ps1') -Raw
        ([regex]::Matches($endpoints,'-Authentication')).Count | Should -Be 5
    }
    It 'denies calendar rendering and order retrieval before any staff-only work for customers' {
        $global:Roles=@()
        $calendarRender=Get-ContentBlock (Join-Path $root 'dashboards\ButcherShop\pages\calendar.ps1')
        (& $calendarRender | ConvertTo-Json -Depth 10) | Should -Match 'Staff access is required'
        $cutorderRender=Get-ContentBlock (Join-Path $root 'dashboards\ButcherShop\pages\cutorder.ps1')
        Mock Get-Order { throw 'Unexpected lookup' }
        (& $cutorderRender | ConvertTo-Json -Depth 10) | Should -Match 'private cut-sheet link'
        Should -Invoke Get-Order -Times 0
        foreach($page in @('calendar','cutorder','slotadmin')){
            (Get-Content (Join-Path $root "dashboards\ButcherShop\pages\$page.ps1") -Raw) | Should -Match '-Role @\(''ButcherShop'',\s*''Administrator''\)'
        }
    }
    It 'loads navigation per session and exposes Home, booking and cut education to anonymous users' {
        $source=Get-Content (Join-Path $root 'dashboards\ButcherShop\ButcherShop.ps1') -Raw
        $source | Should -Match 'LoadNavigation\s+= \$navigation'
        $tokens=$null; $errors=$null
        $ast=[Management.Automation.Language.Parser]::ParseInput($source,[ref]$tokens,[ref]$errors)
        $assignment=$ast.Find({param($n) $n -is [Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq '$navigation'},$true)
        $render=[scriptblock]::Create($assignment.Right.Extent.Text.TrimStart('{').TrimEnd('}'))
        $global:Roles=@()
        $json=& $render | ConvertTo-Json -Depth 40
        $json | Should -Match 'Home|Book Slot'
        $json | Should -Match '"label":\s*"Know Your Cuts"'
        $json | Should -Not -Match '"label":\s*"(Calendar|Slot Admin|Cut Order)"'
        foreach($role in @('ButcherShop','Administrator')){
            $global:Roles=@($role)
            $json=& $render | ConvertTo-Json -Depth 40
            $json | Should -Match '"label":\s*"Calendar"'
            $json | Should -Match '"label":\s*"Slot Admin"'
        }
    }
    It 'configures a taller staff calendar using the native CalendarKit height parameter' {
        Import-Module 'C:\Users\stephen\Documents\GIt\PowerShellUniversal\PowerShellUniversal.Component.CalendarKit\PowerShellUniversal.Component.CalendarKit\PowerShellUniversal.Component.CalendarKit.psd1' -ErrorAction Stop
        $path=Join-Path $root 'dashboards\ButcherShop\pages\calendar.ps1'
        $tokens=$null; $errors=$null
        $ast=[Management.Automation.Language.Parser]::ParseFile($path,[ref]$tokens,[ref]$errors)
        $command=$ast.Find({param($n) $n -is [Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'New-UDManagedCalendarKit'},$true)
        $calendar=& ([scriptblock]::Create($command.Extent.Text))
        $calendar.height | Should -Be 960
        $calendar.defaultView | Should -Be 'month'
        $calendar.apiBase | Should -Be '/butchershop-calendarkit'
    }
}
