BeforeAll {
    Import-Module 'C:\Program Files (x86)\Universal\Modules\Universal\Devolutions.PowerShellUniversal.psd1'
    $path=Join-Path $PSScriptRoot '..\src\PowerShellUniversal.Apps.ButcherShop\dashboards\ButcherShop\pages\book.ps1'
    $tokens=$null; $errors=$null
    $ast=[Management.Automation.Language.Parser]::ParseFile($path,[ref]$tokens,[ref]$errors)
    $source=Get-Content $path -Raw
    $styles=(Import-PowerShellDataFile -Path (Join-Path (Split-Path (Split-Path $path)) 'theme.psd1')).components.MuiCssBaseline.styleOverrides
    function Get-BSAvailableSlot { param($Species,$Shop,$Portion) }
    function Get-StepRenderer {
        param([string]$Id)
        $step=$ast.FindAll({param($n) $n -is [Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'New-UDStep'},$true) |
            Where-Object {$_.Extent.Text -match ("-Id '"+[regex]::Escape($Id)+"'")} | Select-Object -First 1
        $block=$step.Find({param($n) $n -is [Management.Automation.Language.ScriptBlockExpressionAst]},$true)
        [scriptblock]::Create($block.ScriptBlock.Extent.Text.TrimStart('{').TrimEnd('}'))
    }
}
Describe 'Responsive booking workspace' {
    It 'renders the stepper as a sibling of the intro, never inside its logo column' {
        $workspaceCommand=$ast.Find({param($n) $n -is [Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'New-UDElement' -and $n.Extent.Text -match "^New-UDElement -Tag div -Attributes @\{ className = 'grf-booking' \}"},$true)
        $render=[scriptblock]::Create($workspaceCommand.Extent.Text)
        Mock New-UDDynamic { New-UDElement -Tag div -Id 'stepperdynamic' }
        $workspace=& $render
        $workspace.Attributes.className | Should -Be 'grf-booking'
        @($workspace.Content).Count | Should -Be 2
        $workspace.Content[0].Attributes.className | Should -Be 'grf-booking-intro'
        @($workspace.Content[0].Content).Count | Should -Be 2
        $workspace.Content[1].Id | Should -Be 'stepper-wrapper'
        $workspace.Content[1].Content.Id | Should -Be 'stepperdynamic'
    }
    It 'uses a full centered workspace rather than a five-column nested form' {
        $errors.Count | Should -Be 0
        $styles[0]['.grf-booking'].maxWidth | Should -Be '1040px'
        $source | Should -Match "className = 'grf-booking-intro'"
        $source | Should -Not -Match 'MediumSize 5|#f5f7fa|#1976d2|color = ''#666'''
        $styles[3]['@media (max-width: 650px)']['.grf-booking .grf-animal-fields'].gridTemplateColumns | Should -Be '1fr'
    }
    It 'renders all customer controls using the installed PSU components' {
        $json=& (Get-StepRenderer customer) | ConvertTo-Json -Depth 40
        foreach($id in @('firstName','lastName','phone','email','notes')) {
            $json | Should -Match ('"id":\s*"'+$id+'"')
        }
    }
    It 'renders animal selectors and a theme-safe information panel' {
        $json=& (Get-StepRenderer animal-step) | ConvertTo-Json -Depth 40
        $json | Should -Match 'grf-step-note'
        $json | Should -Match 'grf-animal-fields'
        foreach($id in @('animal','shop','portion')) {$json | Should -Match ('"id":\s*"'+$id+'"')}
        $json | Should -Not -Match '#f5f7fa'
    }
    It 'renders the review with customer details and inherited readable colors' {
        $EventData=@{Context=@{firstName='Test';lastName='Customer';phone='555-0100';email='test@example.test';notes='Keep packages labeled';animal='Beef';portion='Half';shop='Don';'chosen-slot'='2030-12-11'}}
        $json=& (Get-StepRenderer place-order) | ConvertTo-Json -Depth 50
        $json | Should -Match 'Review your booking'
        $json | Should -Match 'Test Customer'
        $json | Should -Match 'Keep packages labeled'
        $json | Should -Not -Match '#666|#555'
    }
    It 'renders available dates without creating a booking or sending an email' {
        $EventData=@{Context=@{animal='Beef';shop='Don';portion='Half'}}
        Mock Get-UDElement { @{value='Half'} } -ParameterFilter {$Id -eq 'portion'}
        Mock Get-BSAvailableSlot { @(@{SlotDate='2030-12-11';AvailableUnits=4;AvailableHalves=2}) }
        $json=& (Get-StepRenderer slots) | ConvertTo-Json -Depth 40
        $json | Should -Match '"id":\s*"chosen-slot"'
        $json | Should -Match '2030-12-11'
        $json | Should -Match 'grf-step-note'
        Should -Invoke Get-BSAvailableSlot -Exactly 1 -ParameterFilter {$Species -eq 'Beef' -and $Shop -eq 'Don' -and $Portion -eq 'Half'}
    }
}
