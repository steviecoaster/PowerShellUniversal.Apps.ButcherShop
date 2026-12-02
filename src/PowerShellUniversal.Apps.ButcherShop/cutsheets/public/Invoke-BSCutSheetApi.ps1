function Invoke-BSCutSheetApi {
    <#
    .SYNOPSIS
    Serves and saves the email-authorized McConnell beef or hog cutting sheet.
    #>
    [CmdletBinding()]
    param([string]$Token, [ValidateSet('GET', 'POST')][string]$Method, [string]$Body)
    $status = 200
    $html = ''
    $headers = @{
        'Cache-Control' = 'no-store'
        'Referrer-Policy' = 'no-referrer'
        'X-Content-Type-Options' = 'nosniff'
        'Content-Security-Policy' = "default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; frame-ancestors 'none'; base-uri 'none'"
    }
    try {
        $order = Get-BSCutSheetOrder $Token
        $hog = $false
        if (-not $order) { $order = Get-BSHogCutSheetOrder $Token; $hog = $true }
        $don = $false
        if (-not $order) {
            $order = Get-BSDonCutSheetOrder -Token $Token
            if ($order) { $don = $true; $hog = $order.Species -eq 'Hog' }
        }
        if (-not $order) { throw [UnauthorizedAccessException]::new('This cut-sheet link is invalid, expired, or no longer available. Contact the shop for a new link.') }
        if ($Method -eq 'POST') {
            $fields = ConvertFrom-BSCutSheetForm $Body
            if ([string]$fields.csrf -cne (Get-BSCutSheetHash "submit:$Token")) { throw [UnauthorizedAccessException]::new('Invalid form authorization. Reopen your email link and try again.') }
            try {
                if ($don) {
                    $values = ConvertTo-BSDonCutSheet -Fields $fields -Species $order.Species
                    Save-BSDonCutSheet -Token $Token -Values $values -Species $order.Species
                }
                elseif ($hog) {
                    $values = ConvertTo-BSHogCutSheet -Fields $fields -Portion $order.HogPortion
                    Save-BSHogCutSheet -Token $Token -Values $values
                }
                else {
                    $values = ConvertTo-BSBeefCutSheet $fields
                    Save-BSBeefCutSheet -Token $Token -Values $values
                }
                $status = 303
                $headers.Location = "/butchershop-cutsheet/$Token"
            }
            catch [ArgumentException] {
                $status = 400
                $renderer = if ($don) { 'Get-BSDonCutSheetFormHtml' } elseif ($hog) { 'Get-BSHogCutSheetHtml' } else { 'Get-BSBeefCutSheetHtml' }
                $html = & $renderer -Order $order -Token $Token -Fields $fields -Notice $_.Exception.Message -ErrorNotice
            }
        }
        else {
            $notice = if ($order.SavedOrderId) { 'Your cutting sheet has been saved. You may review or update it below.' } else { '' }
            $renderer = if ($don) { 'Get-BSDonCutSheetFormHtml' } elseif ($hog) { 'Get-BSHogCutSheetHtml' } else { 'Get-BSBeefCutSheetHtml' }
            $html = & $renderer -Order $order -Token $Token -Notice $notice
        }
    }
    catch [UnauthorizedAccessException] {
        $status = 404
        $html = '<!doctype html><html lang="en"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Cut sheet unavailable</title><h1>Cut sheet unavailable</h1><p>' + [Net.WebUtility]::HtmlEncode($_.Exception.Message) + '</p></html>'
    }
    catch [ArgumentException] {
        $status = 400
        $html = '<!doctype html><html lang="en"><title>Invalid form</title><h1>Invalid form</h1><p>' + [Net.WebUtility]::HtmlEncode($_.Exception.Message) + '</p></html>'
    }
    catch {
        Write-Error -Message "Cut-sheet operation failed: $($_.Exception.Message)" -ErrorAction Continue
        $status = 500
        $html = '<!doctype html><html lang="en"><title>Cut sheet error</title><h1>Unable to load or save the cut sheet</h1><p>Nothing is confirmed saved. Please try again or contact the shop.</p></html>'
    }
    New-PSUApiResponse -StatusCode $status -ContentType 'text/html; charset=utf-8' -Body $html -Headers $headers
}
