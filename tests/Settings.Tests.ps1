BeforeAll {
    Import-Module 'C:\Program Files (x86)\Universal\Modules\Universal\Devolutions.PowerShellUniversal.psd1' -ErrorAction Stop
    . (Join-Path $PSScriptRoot '..\src\PowerShellUniversal.Apps.ButcherShop\functions\public\Settings.ps1')
    $settingsRoot = Join-Path $PSScriptRoot '..\src\PowerShellUniversal.Apps.ButcherShop'
}

Describe 'Administrator settings in PSU Secrets' {
    BeforeEach {
        $global:Roles = @('Administrator')
        $script:metadata = $null
        $script:storedValue = $null
        Mock Get-PSUVariable { $script:metadata }
        Mock Get-Item { $script:storedValue } -ParameterFilter { $LiteralPath -like 'Secret:*' }
        Mock New-PSUVariable {
            $script:metadata = [PowerShellUniversal.Variable]@{ Id=1;Name=$Name;Secret=$true;Vault=$Vault;Type='System.String' }
            $script:storedValue = $Value
        }
        Mock Set-PSUVariable { $script:storedValue = $InputObject }
        Mock Write-Error {}
    }
    AfterAll { Remove-Variable Roles -Scope Global -ErrorAction SilentlyContinue }
    It 'creates validated domain and origin secrets in the PSU Database vault' {
        Set-BSSettingSecret -Name ButcherShopPublicUrl -Value 'https://psu.willywonka.dev/'
        Should -Invoke New-PSUVariable -Times 1 -ParameterFilter { $Name -eq 'ButcherShopPublicUrl' -and $Value -eq 'https://psu.willywonka.dev' -and $Vault -eq 'Database' -and $Integrated -and $Database }
        $script:metadata = $null
        Set-BSSettingSecret -Name ButcherShopEmailDomain -Value 'WILLYWONKA.DEV'
        Should -Invoke New-PSUVariable -Times 1 -ParameterFilter { $Name -eq 'ButcherShopEmailDomain' -and $Value -eq 'willywonka.dev' }
    }
    It 'updates an existing key without changing its vault and verifies read-back' {
        $script:metadata = [PowerShellUniversal.Variable]@{Id=42;Name='ResendKey';Secret=$true;Vault='BuiltInLocalVault'}
        Set-BSSettingSecret -Name ResendKey -Value 're_test_fixture_only'
        Should -Invoke Set-PSUVariable -Times 1 -ParameterFilter { $Id -eq 42 -and $InputObject -eq 're_test_fixture_only' -and $Integrated }
        Should -Invoke New-PSUVariable -Times 0
        $script:metadata.Vault | Should -Be 'BuiltInLocalVault'
    }
    It 'denies unauthorized writes before querying or changing secrets' {
        $global:Roles = @('ButcherShop')
        { Set-BSSettingSecret -Name ResendKey -Value 're_test_fixture_only' } | Should -Throw '*Only Administrators*'
        Should -Invoke Get-PSUVariable -Times 0
        Should -Invoke New-PSUVariable -Times 0
    }
    It 'rejects unsafe domain and origin values and invalid keys before saving' {
        foreach($value in @('http://psu.willywonka.dev','https://x.test/path','https://u:p@x.test','https://x.test?key=value','https://x.test/#part')) {
            { Set-BSSettingSecret -Name ButcherShopPublicUrl -Value $value } | Should -Throw '*HTTPS origin*'
        }
        foreach($value in @('https://willywonka.dev','orders@willywonka.dev',"willywonka.dev`r`nBcc: x",'-x.test')) {
            { Set-BSSettingSecret -Name ButcherShopEmailDomain -Value $value } | Should -Throw '*DNS domain*'
        }
        { Set-BSSettingSecret -Name ResendKey -Value 'invalid' } | Should -Throw '*valid Resend*'
        Should -Invoke New-PSUVariable -Times 0
    }
    It 'never logs provider exceptions containing credentials and never claims success on read-back mismatch' {
        Mock New-PSUVariable { throw 'provider included re_sensitive_fixture' }
        { Set-BSSettingSecret -Name ResendKey -Value 're_test_fixture_only' } | Should -Throw '*Unable to save*'
        Should -Invoke Write-Error -Times 1 -ParameterFilter { $Message -notmatch 'sensitive|fixture_only' }
        Mock New-PSUVariable {
            $script:metadata = [PowerShellUniversal.Variable]@{Id=1;Secret=$true}
            $script:storedValue = 'old-value'
        }
        { Set-BSSettingSecret -Name ResendKey -Value 're_test_fixture_only' } | Should -Throw '*No successful save*'
    }
    It 'uses explicit defaults only for unconfigured domains and fails for unavailable or invalid secrets' {
        (Get-BSEmailSettings).PublicUrl | Should -Be 'https://psu.willywonka.dev'
        (Get-BSEmailSettings).EmailDomain | Should -Be 'willywonka.dev'
        { Get-BSSettingSecret -Name ResendKey } | Should -Throw '*Configure*'
        $script:metadata = [PowerShellUniversal.Variable]@{Id=1;Secret=$true;MissingSecret=$true}
        { Get-BSEmailSettings } | Should -Throw '*unavailable*'
        $script:metadata.MissingSecret=$false
        $script:storedValue='http://unsafe.test'
        { Get-BSEmailSettings } | Should -Throw '*HTTPS origin*'
    }
    It 'does not run protected settings content for nonadministrators' {
        $global:Roles=@('Customer')
        New-UDProtect -Role Administrator -Content { 'private-settings' } | Should -BeNullOrEmpty
        $global:Roles=@('Administrator')
        New-UDProtect -Role Administrator -Content { 'private-settings' } | Should -Be 'private-settings'
    }
    It 'renders a role-restricted page, protected gear and a blank password field using installed PSU commands' {
        $script:metadata=$null
        . (Join-Path $settingsRoot 'dashboards\ButcherShop\pages\settings.ps1')
        $settings.Role | Should -Contain 'Administrator'
        $pageSource=Get-Content (Join-Path $settingsRoot 'dashboards\ButcherShop\pages\settings.ps1') -Raw
        $pageSource | Should -Match 'New-UDProtect -Role Administrator'
        $pageSource | Should -Not -Match '-Value.*ResendKey'
        $textbox=New-UDTextbox -Id 'test-password' -Type password
        $textbox.type | Should -Not -BeNullOrEmpty
        $appSource=Get-Content (Join-Path $settingsRoot 'dashboards\ButcherShop\ButcherShop.ps1') -Raw
        $appSource | Should -Match 'HeaderContent.*='
        $appSource | Should -Match 'New-UDProtect -Role Administrator'
        New-UDIcon -Icon Gear | Should -Not -BeNullOrEmpty
        $tokens=$null; $errors=$null
        $ast=[Management.Automation.Language.Parser]::ParseInput($pageSource,[ref]$tokens,[ref]$errors)
        $content=$ast.Find({param($node) $node -is [Management.Automation.Language.ScriptBlockExpressionAst]},$true)
        $render=[scriptblock]::Create($content.ScriptBlock.Extent.Text.TrimStart('{').TrimEnd('}'))
        $ui= & $render | ConvertTo-Json -Depth 60
        $ui | Should -Match 'settings-resend-key'
        $ui | Should -Match 'settings-public-url'
        $ui | Should -Match 'settings-email-domain'
        $ui | Should -Not -Match 're_test_fixture_only'
    }
}

Describe 'Configured email sender payload' {
    BeforeAll {
        . 'C:\Users\stephen\Documents\GIt\ButcherShop\ButcherShop\functions\private\Send-ResendMessage.ps1'
        function Resolve-EmailTemplate { param($Template,$Data) 'Rendered template' }
        $script:EmailTemplates=@{OrderConfirmation='Template'}
    }
    It 'uses orders at the configured domain and sends no request for an invalid domain' {
        Mock Invoke-RestMethod { [pscustomobject]@{id='test-message'} }
        $order=[pscustomobject]@{OrderId=1;EmailDomain='willywonka.dev';CustomerEmail='test@example.test'}
        Send-ResendMessage -Order $order -ApiKey 'fixture-only' | Out-Null
        Should -Invoke Invoke-RestMethod -Times 1 -ParameterFilter { ($Body | ConvertFrom-Json).from -eq 'Orders <orders@willywonka.dev>' }
        $order.EmailDomain="evil.test`r`nBcc: bad"
        { Send-ResendMessage -Order $order -ApiKey 'fixture-only' } | Should -Throw '*DNS domain*'
        Should -Invoke Invoke-RestMethod -Times 1 -Exactly
    }
}
