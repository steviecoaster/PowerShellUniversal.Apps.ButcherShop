BeforeAll {
    . (Join-Path $PSScriptRoot '..\src\PowerShellUniversal.Apps.ButcherShop\functions\public\Send-BSOrderConfirmation.ps1')
    function Get-Order { [CmdletBinding()]param($OrderId) }
    function New-BSBeefCutSheetLink { [CmdletBinding()]param($OrderId,$BaseUrl) }
    function New-BSHogCutSheetLink { [CmdletBinding()]param($OrderId,$BaseUrl) }
    function New-BSDonBeefCutSheetLink { [CmdletBinding()]param($OrderId,$BaseUrl) }
    function New-BSDonHogCutSheetLink { [CmdletBinding()]param($OrderId,$BaseUrl) }
    function Get-BSEmailSettings { [CmdletBinding()]param() }
    function Get-BSSettingSecret { [CmdletBinding()]param($Name) }
    function Send-ResendMessage { [CmdletBinding()]param($Order,$ApiKey) }
}

Describe 'Confirmed order emails' {
    BeforeEach {
        $script:order = [pscustomobject]@{OrderId=8;Status='Confirmed';Species='Hog';SlotShop='McConnell';CustomerEmail='test@example.test'}
        Mock Get-Order { $script:order }
        Mock New-BSHogCutSheetLink { 'https://example.test/hog-private' }
        Mock New-BSBeefCutSheetLink { 'https://example.test/beef-private' }
        Mock New-BSDonBeefCutSheetLink { 'https://example.test/don-beef-private' }
        Mock New-BSDonHogCutSheetLink { 'https://example.test/don-hog-private' }
        Mock Send-ResendMessage { [pscustomobject]@{id='message-1'} }
        Mock Get-BSEmailSettings { [pscustomobject]@{PublicUrl='https://psu.willywonka.dev';EmailDomain='willywonka.dev'} }
        Mock Get-BSSettingSecret { 'test-only' }
    }
    It 'sends the saved recipient and private hog link and returns provider acceptance' {
        $result = Send-BSOrderConfirmation -OrderId 8 -ApiKey 'test-only'
        $result.OrderId | Should -Be 8
        $result.Recipient | Should -Be 'test@example.test'
        $result.MessageId | Should -Be 'message-1'
        Should -Invoke Send-ResendMessage -Times 1 -Exactly -ParameterFilter {
            $Order.OrderId -eq 8 -and $Order.CutSheetUrl -eq 'https://example.test/hog-private' -and $ApiKey -eq 'test-only'
        }
    }
    It 'uses the configured origin for both shops and the configured sender domain' {
        $script:order.Species = 'Beef'
        Send-BSOrderConfirmation -OrderId 8 -ApiKey 'test-only' | Out-Null
        Should -Invoke New-BSBeefCutSheetLink -Times 1
        $script:order.SlotShop = 'Don'
        Send-BSOrderConfirmation -OrderId 8 -ApiKey 'test-only' | Out-Null
        Should -Invoke New-BSBeefCutSheetLink -Times 1 -Exactly
        Should -Invoke Send-ResendMessage -Times 1 -ParameterFilter { $Order.SlotShop -eq 'Don' -and $Order.CutSheetUrl -eq 'https://example.test/don-beef-private' -and $Order.EmailDomain -eq 'willywonka.dev' }
        Should -Invoke New-BSBeefCutSheetLink -Times 1 -ParameterFilter { $BaseUrl -eq 'https://psu.willywonka.dev' }
        Should -Invoke New-BSDonBeefCutSheetLink -Times 1 -ParameterFilter { $BaseUrl -eq 'https://psu.willywonka.dev' }
    }
    It 'uses a private Don hog link rather than the legacy order-number URL' {
        $script:order.SlotShop='Don'
        Send-BSOrderConfirmation -OrderId 8 | Out-Null
        Should -Invoke New-BSDonHogCutSheetLink -Times 1 -ParameterFilter { $BaseUrl -eq 'https://psu.willywonka.dev' }
        Should -Invoke Send-ResendMessage -Times 1 -ParameterFilter { $Order.CutSheetUrl -eq 'https://example.test/don-hog-private' }
    }
    It 'reads the Resend secret when no explicit key is supplied' {
        Send-BSOrderConfirmation -OrderId 8 | Out-Null
        Should -Invoke Get-BSSettingSecret -Times 1 -ParameterFilter { $Name -eq 'ResendKey' }
        Should -Invoke Send-ResendMessage -Times 1 -ParameterFilter { $ApiKey -eq 'test-only' }
    }
    It 'rejects canceled orders and missing recipients before sending' {
        $script:order.Status = 'Cancelled'
        { Send-BSOrderConfirmation -OrderId 8 -ApiKey 'test-only' } | Should -Throw '*confirmed order*'
        $script:order.Status = 'Confirmed'
        $script:order.CustomerEmail = ''
        { Send-BSOrderConfirmation -OrderId 8 -ApiKey 'test-only' } | Should -Throw '*no customer email*'
        Should -Invoke Send-ResendMessage -Times 0
    }
    It 'surfaces provider failures and never treats an empty response as success' {
        Mock Send-ResendMessage { throw 'Provider rejected the request' }
        { Send-BSOrderConfirmation -OrderId 8 -ApiKey 'test-only' } | Should -Throw '*Provider rejected*'
        Mock Send-ResendMessage { $null }
        { Send-BSOrderConfirmation -OrderId 8 -ApiKey 'test-only' } | Should -Throw '*message ID*'
    }
    It 'uses a distinct action field so the Order column cannot override its button renderer' {
        $page = Join-Path $PSScriptRoot '..\src\PowerShellUniversal.Apps.ButcherShop\dashboards\ButcherShop\pages\slotadmin.ps1'
        $tokens = $null
        $errors = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($page,[ref]$tokens,[ref]$errors)
        $errors.Count | Should -Be 0
        $column = $ast.FindAll({
            param($node)
            $node -is [System.Management.Automation.Language.CommandAst] -and
            $node.GetCommandName() -eq 'New-UDTableColumn' -and $node.Extent.Text -match "confirmation-action"
        },$true) | Select-Object -First 1
        $column.Extent.Text | Should -Match '-Property ConfirmationAction'
        $column.Extent.Text | Should -Match '\$EventData.OrderId'
        $column.Extent.Text | Should -Match "-Text 'Resend email'"
    }
}
