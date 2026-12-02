function ConvertTo-BSCutSheetPrintHtml {
    param([string]$Html, [psobject]$Order, [string]$Species)

    # Reuse the PDF layouts, replacing controls with static, already-encoded answers.
    $html = [regex]::Replace($Html, '<input\b[^>]*>', [Text.RegularExpressions.MatchEvaluator]{
        param($match)
        $tag = $match.Value
        if ($tag -match 'type="hidden"') { return '' }
        if ($tag -match 'type="(?:checkbox|radio)"') {
            $checked = $tag -match '\schecked(?:\s|>)'
            $mark = if ($checked) { '&#9745;' } else { '&#9744;' }
            $label = if ($checked) { 'Selected' } else { 'Not selected' }
            return "<span class=`"print-check`" role=`"img`" aria-label=`"$label`">$mark</span>"
        }
        $class = [regex]::Match($tag, 'class="([^"]*)"').Groups[1].Value
        $value = [regex]::Match($tag, 'value="([^"]*)"').Groups[1].Value
        if (-not $value) { $value = '&mdash;' }
        "<span class=`"print-value $class`">$value</span>"
    })
    $html = [regex]::Replace($html, '<select\b[^>]*>(.*?)</select>', [Text.RegularExpressions.MatchEvaluator]{
        param($match)
        $selected = [regex]::Match($match.Groups[1].Value, '<option\b[^>]*\sselected[^>]*>(.*?)</option>')
        $value = if ($selected.Success) { $selected.Groups[1].Value } else { '&mdash;' }
        "<span class=`"print-value`">$value</span>"
    }, [Text.RegularExpressions.RegexOptions]::Singleline)
    $html = [regex]::Replace($html, '<textarea\b[^>]*>(.*?)</textarea>', '<div class="print-instructions">$1</div>', [Text.RegularExpressions.RegexOptions]::Singleline)
    $html = [regex]::Replace($html, '</?form\b[^>]*>', '')
    $html = [regex]::Replace($html, '<div class="actions">.*?</div>', '', [Text.RegularExpressions.RegexOptions]::Singleline)
    $html = [regex]::Replace($html, '<p class="order">.*?</p>', '', [Text.RegularExpressions.RegexOptions]::Singleline)
    $portion = if ($Species -eq 'Beef') { $Order.BeefPortion } else { $Order.HogPortion }
    $summary = [Net.WebUtility]::HtmlEncode("Order #$($Order.OrderId) | $portion $($Species.ToLowerInvariant()) | $($Order.SlotDate) | Confirmed")
    $toolbar = '<div class="print-toolbar"><strong>Saved cutorder &middot; Read-only</strong><button id="print-cutorder" type="button">Print Cutorder</button></div>'
    $html = $html.Replace('<main class="paper">', "<main class=`"paper`">$toolbar<p class=`"print-order`">$summary</p>")
    $styles = @'
<style>
.print-toolbar { display: flex; justify-content: space-between; align-items: center; gap: 16px; margin-bottom: 20px; font-size: 14px; }
.print-order { font-size: 12px; border-bottom: 1px solid #555; padding-bottom: 10px; }
.print-value { display: inline-block; border-bottom: 1px solid #555; padding: 5px 3px; min-width: 28px; white-space: pre-wrap; overflow-wrap: anywhere; }
.print-check { display: inline-block; font-family: "Segoe UI Symbol", Arial, sans-serif; color: #111; }
.print-instructions { white-space: pre-wrap; overflow-wrap: anywhere; border-bottom: 1px solid #555; padding: 8px 0; min-height: 36px; }
@media(max-width: 650px) { .print-toolbar { flex-wrap: wrap; } }
@media print {
 .print-toolbar { display: none; }
 .print-value { padding: 2px; }
 .print-order { margin: 0 0 10px; }
 .notice { display: flex; }
 .instructions { margin-top: 14px; }
 .line, .roasts, .sausage label, .contact { break-inside: avoid; }
 .print-instructions { height: auto; padding: 4px 0; }
}
</style>
'@
    $html.Replace('</head>', "$styles</head>")
}
