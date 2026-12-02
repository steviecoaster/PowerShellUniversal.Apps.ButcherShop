function Send-BSOrderConfirmation {
    <#
    .SYNOPSIS
    Sends or resends a confirmed order's email with its private McConnell cut-sheet link.
    .PARAMETER OrderId
    The confirmed order to send, without modifying its reservation.
    .PARAMETER ApiKey
    Resend API key supplied by the trusted PSU runspace.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidateRange(1, [int]::MaxValue)][int]$OrderId,
        [string]$ApiKey
    )
    $order = Get-Order -OrderId $OrderId -ErrorAction Stop
    if (-not $order -or $order.Status -ne 'Confirmed') {
        throw 'Only an existing confirmed order can receive a confirmation email.'
    }
    if ([string]::IsNullOrWhiteSpace($order.CustomerEmail)) {
        throw "Order #$OrderId has no customer email address."
    }
    $null = [System.Net.Mail.MailAddress]::new($order.CustomerEmail)
    $settings = Get-BSEmailSettings
    if (-not $PSBoundParameters.ContainsKey('ApiKey')) { $ApiKey = Get-BSSettingSecret -Name ResendKey }
    if ([string]::IsNullOrWhiteSpace($ApiKey)) { throw 'Configure the ResendKey PSU secret before sending email.' }
    if ($order.SlotShop -eq 'McConnell') {
        $url = switch ($order.Species) {
            Beef { New-BSBeefCutSheetLink -OrderId $OrderId -BaseUrl $settings.PublicUrl -ErrorAction Stop }
            Hog { New-BSHogCutSheetLink -OrderId $OrderId -BaseUrl $settings.PublicUrl -ErrorAction Stop }
            default { throw 'Unsupported order species.' }
        }
        $order | Add-Member -NotePropertyName CutSheetUrl -NotePropertyValue $url -Force
    }
    else {
        if ($order.SlotShop -ne 'Don') { throw 'Unsupported order shop.' }
        $url = switch ($order.Species) {
            Beef { New-BSDonBeefCutSheetLink -OrderId $OrderId -BaseUrl $settings.PublicUrl -ErrorAction Stop }
            Hog { New-BSDonHogCutSheetLink -OrderId $OrderId -BaseUrl $settings.PublicUrl -ErrorAction Stop }
            default { throw 'Unsupported order species.' }
        }
        $order | Add-Member -NotePropertyName CutSheetUrl -NotePropertyValue $url -Force
    }
    $order | Add-Member -NotePropertyName EmailDomain -NotePropertyValue $settings.EmailDomain -Force
    $response = Send-ResendMessage -Order $order -ApiKey $ApiKey -ErrorAction Stop
    if (-not $response.id) { throw 'The email provider did not return a message ID. Delivery is not confirmed; check provider logs before retrying.' }
    [pscustomobject]@{ OrderId = $OrderId; Recipient = $order.CustomerEmail; MessageId = $response.id }
}
