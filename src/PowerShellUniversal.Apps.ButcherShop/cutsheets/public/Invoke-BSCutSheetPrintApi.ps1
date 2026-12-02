function Invoke-BSCutSheetPrintApi {
    <#
    .SYNOPSIS
    Serves a staff-only, read-only printable saved Don or McConnell beef or hog cutorder.
    #>
    [CmdletBinding()]
    param([string]$OrderId, [string[]]$Roles)
    $headers = @{
        'Cache-Control' = 'no-store'
        'Referrer-Policy' = 'no-referrer'
        'X-Content-Type-Options' = 'nosniff'
        'Content-Security-Policy' = "default-src 'none'; style-src 'unsafe-inline'; form-action 'none'; frame-ancestors 'none'; base-uri 'none'"
    }
    $status = 200
    $html = ''
    if (-not ($Roles -contains 'Administrator' -or $Roles -contains 'ButcherShop')) {
        $status = 403
        $html = '<h1>Access denied</h1><p>Only ButcherShop staff can view saved cutorders.</p>'
    }
    else {
        $id = 0
        if ($OrderId -notmatch '^[1-9][0-9]*$' -or -not [int]::TryParse($OrderId, [ref]$id)) {
            $status = 400
            $html = '<h1>Invalid order</h1><p>A valid order number is required.</p>'
        }
        else {
            try {
                $order = Get-BSCutSheetOrder -OrderId $id
                $species = 'Beef'
                if (-not $order) { $order = Get-BSHogCutSheetOrder -OrderId $id; $species = 'Hog' }
                $don = $false
                if (-not $order) {
                    $order = Get-BSDonCutSheetOrder -OrderId $id
                    if ($order) { $species = $order.Species; $don = $true }
                }
                if (-not $order) {
                    $status = 404
                    $html = '<h1>Cutorder unavailable</h1><p>This view requires a confirmed Don or McConnell beef or hog order.</p>'
                }
                elseif (-not $order.SavedOrderId) {
                    $status = 404
                    $html = '<h1>Cut sheet not submitted yet</h1><p>The customer has not saved a cut sheet for this order. Resend the confirmation email from Slot Admin if needed.</p>'
                }
                else {
                    $notice = ''
                    if (-not $don -and $species -eq 'Hog' -and -not $order.SausageChoices -and
                        ($order.SausageRegular -or $order.SausageSweetItalian -or $order.SausageHotItalian)) {
                        $flavors = @(
                            if ($order.SausageRegular) { 'Regular' }
                            if ($order.SausageSweetItalian) { 'Sweet Italian' }
                            if ($order.SausageHotItalian) { 'Hot Italian' }
                        )
                        $formats = @(
                            if ($order.SausageBulk) { 'Bulk' }
                            if ($order.SausageBigLinks) { 'Big links' }
                            if ($order.SausageSmallLinks) { 'Small links' }
                            if ($order.SausageQuarterLbPatties) { 'Quarter-pound patties' }
                        )
                        $notice = "Legacy sausage selections: flavors ($($flavors -join ', ')); formats ($($formats -join ', ')). Exact pairings were not stored. Confirm with the customer; unchecked boxes below do not mean no sausage was requested."
                    }
                    if ($don) { $html = Get-BSDonCutSheetHtml -Order $order }
                    else {
                        $renderer = if ($species -eq 'Beef') { 'Get-BSBeefCutSheetHtml' } else { 'Get-BSHogCutSheetHtml' }
                        $html = & $renderer -Order $order -Notice $notice
                    }
                    $html = ConvertTo-BSCutSheetPrintHtml -Html $html -Order $order -Species $species
                    $printScript = 'document.getElementById("print-cutorder").addEventListener("click",function(){window.print();});'
                    $hash = [Convert]::ToBase64String([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($printScript)))
                    $headers['Content-Security-Policy'] += "; script-src 'sha256-$hash'"
                    $html = $html.Replace('</body>', "<script>$printScript</script></body>")
                }
            }
            catch {
                Write-Error -Message "Cutorder print view failed for order #${id}: $($_.Exception.Message)" -ErrorAction Continue
                $status = 500
                $html = '<h1>Unable to load cutorder</h1><p>Please try again or contact the shop.</p>'
            }
        }
    }
    if ($status -ne 200) {
        $html = '<!doctype html><html lang="en"><head><meta name="viewport" content="width=device-width, initial-scale=1"><title>Cutorder</title></head><body>' + $html + '</body></html>'
    }
    New-PSUApiResponse -StatusCode $status -ContentType 'text/html; charset=utf-8' -Body $html -Headers $headers
}
