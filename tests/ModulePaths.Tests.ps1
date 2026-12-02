BeforeAll {
    $root = Join-Path $PSScriptRoot '..\src\PowerShellUniversal.Apps.ButcherShop'
    . (Join-Path $root 'functions' 'private' 'Get-ButcherShopDataPath.ps1')
}
Describe 'Cross-platform module data paths' {
    BeforeEach {
        $originalProgramData = $env:ProgramData
        $originalHome = $env:HOME
        $env:ProgramData = $TestDrive
        $env:HOME = $TestDrive
    }
    AfterEach {
        $env:ProgramData = $originalProgramData
        $env:HOME = $originalHome
        Get-Module ButcherShop.Scheduling, ButcherShop.CutSheets, PowerShellUniversal.Apps.ButcherShop |
            Remove-Module -Force
    }
    It 'uses the same explicit default database in both nested modules' {
        Import-Module (Join-Path $root 'Scheduling' 'ButcherShop.Scheduling.psd1') -Force -ErrorAction Stop
        Import-Module (Join-Path $root 'cutsheets' 'ButcherShop.CutSheets.psd1') -Force -ErrorAction Stop
        $expected = Join-Path $TestDrive 'ButcherShop\ButcherShop.db'
        & (Get-Module ButcherShop.Scheduling) { $script:DatabasePath } | Should -Be $expected
        & (Get-Module ButcherShop.CutSheets) { $script:DatabasePath } | Should -Be $expected
        & (Get-Module ButcherShop.Scheduling) { $script:CalendarDatabasePath } |
            Should -Be (Join-Path $TestDrive 'ButcherShop\CalendarKit.db')
    }
    It 'imports with explicit paths even when ProgramData is absent and places the calendar beside the custom database' {
        $env:ProgramData = $null
        $database = Join-Path $TestDrive 'custom\ButcherShop.db'
        Import-Module (Join-Path $root 'Scheduling' 'ButcherShop.Scheduling.psd1') -Force -ArgumentList $database -ErrorAction Stop
        Import-Module (Join-Path $root 'cutsheets' 'ButcherShop.CutSheets.psd1') -Force -ArgumentList $database -ErrorAction Stop
        & (Get-Module ButcherShop.Scheduling) { $script:CalendarDatabasePath } |
            Should -Be (Join-Path $TestDrive 'custom\CalendarKit.db')
        & (Get-Module ButcherShop.CutSheets) { $script:DatabasePath } | Should -Be $database
    }
    It 'preserves an explicitly supplied calendar database path' {
        $database = Join-Path $TestDrive 'custom\ButcherShop.db'
        $calendar = Join-Path $TestDrive 'other\CalendarKit.db'
        Import-Module (Join-Path $root 'Scheduling' 'ButcherShop.Scheduling.psd1') -Force -ArgumentList $database, $calendar -ErrorAction Stop
        & (Get-Module ButcherShop.Scheduling) { $script:CalendarDatabasePath } | Should -Be $calendar
    }
    It 'uses exact on-disk case for every nested module reference' {
        $manifest = Import-PowerShellDataFile (Join-Path $root 'PowerShellUniversal.Apps.ButcherShop.psd1')
        foreach ($relative in $manifest.NestedModules) {
            $segments = $relative -split '[\\/]'
            $directory = $root
            foreach ($segment in $segments | Where-Object { $_ -and $_ -ne '.' }) {
                (@(Get-ChildItem -LiteralPath $directory -Name) -ccontains $segment) | Should -BeTrue
                $directory = Join-Path $directory $segment
            }
        }
        ((Get-Content (Join-Path $root '.universal\endpoints.ps1') -Raw) -cmatch "'CutSheets\\") | Should -BeFalse
    }
    It 'imports the complete manifest against an isolated data directory' {
        Import-Module (Join-Path $root 'PowerShellUniversal.Apps.ButcherShop.psd1') -Force -ErrorAction Stop
        Get-Command New-BSBooking -ErrorAction Stop | Should -Not -BeNullOrEmpty
        Get-Command New-BSDonBeefCutSheetLink -ErrorAction Stop | Should -Not -BeNullOrEmpty
        & (Get-Module PowerShellUniversal.Apps.ButcherShop) { $script:DatabasePath } |
            Should -Be (Join-Path $TestDrive 'ButcherShop\ButcherShop.db')
    }
    It 'validates both manifests and exports only their public functions' {
        foreach ($name in @('Scheduling', 'CutSheets')) {
            $folder = if ($name -eq 'CutSheets') { 'cutsheets' } else { 'Scheduling' }
            $moduleRoot = Join-Path $root $folder
            $manifestPath = Join-Path $moduleRoot "ButcherShop.$name.psd1"
            $manifest = Test-ModuleManifest -Path $manifestPath -ErrorAction Stop
            Import-Module $manifestPath -Force -ErrorAction Stop
            $publicNames = @(Get-ChildItem (Join-Path $moduleRoot 'public') -Filter '*.ps1' -File | Select-Object -ExpandProperty BaseName | Sort-Object)
            $exports = @((Get-Module "ButcherShop.$name").ExportedFunctions.Keys | Sort-Object)
            ($exports -join ',') | Should -Be ($publicNames -join ',')
            ($manifest.ExportedFunctions.Keys | Sort-Object) -join ',' | Should -Be ($publicNames -join ',')
            (Get-Module "ButcherShop.$name").ExportedVariables.Count | Should -Be 0
            (Get-Module "ButcherShop.$name").ExportedAliases.Count | Should -Be 0
            @(Get-ChildItem (Join-Path $moduleRoot 'private') -Filter '*.ps1' -File).Count | Should -BeGreaterThan 0
            foreach ($file in Get-ChildItem $moduleRoot -Recurse -Filter '*.ps1' -File) {
                $tokens = $null; $errors = $null
                $ast = [Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$tokens, [ref]$errors)
                $errors.Count | Should -Be 0
                @($ast.EndBlock.Statements).Count | Should -Be 1
                $ast.EndBlock.Statements[0] -is [Management.Automation.Language.FunctionDefinitionAst] | Should -BeTrue
                $ast.EndBlock.Statements[0].Name | Should -Be $file.BaseName
            }
        }
    }
    It 'resolves cut-sheet templates from the module instead of the extracted function directory' {
        Import-Module (Join-Path $root 'cutsheets' 'ButcherShop.CutSheets.psd1') -Force -ErrorAction Stop
        $templatePath = & (Get-Module ButcherShop.CutSheets) { $script:TemplatePath }
        foreach ($name in @('BeefCutSheet.html', 'HogCutSheet.html', 'DonPrintCutSheet.html')) {
            Test-Path -LiteralPath (Join-Path $templatePath $name) -PathType Leaf | Should -BeTrue
        }
    }
}
