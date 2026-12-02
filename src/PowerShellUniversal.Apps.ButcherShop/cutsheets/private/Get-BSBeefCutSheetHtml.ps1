function Get-BSBeefCutSheetHtml {
    param([psobject]$Order, [string]$Token, [hashtable]$Fields, [string]$Notice, [switch]$ErrorNotice)
    $values = @{}
    foreach ($property in $Order.PSObject.Properties) { $values[$property.Name] = $property.Value }
    if (-not $values.CustomerName) { $values.CustomerName = "$($Order.FirstName) $($Order.LastName)" }
    if (-not $values.Phone) { $values.Phone = $Order.CustomerPhone }
    if ($Fields) {
        foreach ($key in $Fields.Keys) { if ($key -notin @('OrderId', 'BeefPortion', 'SlotDate')) { $values[$key] = $Fields[$key] } }
        foreach ($key in @('RoundSteakTenderized', 'RoundSteakPlain')) { $values[$key] = [int]$Fields.ContainsKey($key) }
    }
    $encode = { param($value) [Net.WebUtility]::HtmlEncode([string]$value) }
    $replacements = @{}
    foreach ($key in $values.Keys) {
        $value = $values[$key]
        if ($value -is [IFormattable]) { $value = $value.ToString($null, [Globalization.CultureInfo]::InvariantCulture) }
        $replacements[$key] = & $encode $value
    }
    foreach ($field in @('CallWhenReady', 'ShortRibs', 'StewMeat', 'Patties', 'Liver', 'Heart', 'Tongue', 'SoupBones')) {
        $options = '<option value="">--</option>'
        foreach ($choice in @('0', '1')) {
            $selected = if ($null -ne $values[$field] -and [string]$values[$field] -ceq $choice) { ' selected' } else { '' }
            $label = if ($choice -eq '0') { '0 / No' } else { 'Yes' }
            $options += "<option value=`"$choice`"$selected>$label</option>"
        }
        $replacements["${field}Options"] = $options
    }
    foreach ($field in @('RoundSteakTenderized', 'RoundSteakPlain')) {
        $replacements["${field}Checked"] = if ([string]$values[$field] -ceq '1') { 'checked' } else { '' }
    }
    $replacements.HalfChecked = if ($Order.BeefPortion -eq 'Half') { 'checked' } else { '' }
    $replacements.WholeChecked = if ($Order.BeefPortion -eq 'Whole') { 'checked' } else { '' }
    $weight = "<input class=`"medium`" name=`"HangingWeight`" type=`"number`" min=`"0`" max=`"10000`" step=`"any`" aria-label=`"Hanging weight`" value=`"$($replacements.HangingWeight)`"> wt."
    $replacements.HalfWeight = if ($Order.BeefPortion -eq 'Half') { $weight } else { '____________wt.' }
    $replacements.WholeWeight = if ($Order.BeefPortion -eq 'Whole') { $weight } else { '____________wt.' }
    $replacements.QuarterPattyChecked = if ($values.PattySize -eq '1/4') { 'checked' } else { '' }
    $replacements.HalfPattyChecked = if ($values.PattySize -eq '1/2') { 'checked' } else { '' }
    $replacements.Action = "/butchershop-cutsheet/$Token"
    $replacements.Csrf = Get-BSCutSheetHash "submit:$Token"
    $replacements.Notice = if ($Notice) {
        $class = if ($ErrorNotice) { 'notice error' } else { 'notice' }
        "<div class=`"$class`" role=`"alert`">$(& $encode $Notice)</div>"
    } else { '' }
    $template = Get-Content -LiteralPath (Join-Path $script:TemplatePath 'BeefCutSheet.html') -Raw
    [regex]::Replace($template, '\{\{(\w+)\}\}', [System.Text.RegularExpressions.MatchEvaluator]{
        param($match)
        [string]$replacements[$match.Groups[1].Value]
    })
}
