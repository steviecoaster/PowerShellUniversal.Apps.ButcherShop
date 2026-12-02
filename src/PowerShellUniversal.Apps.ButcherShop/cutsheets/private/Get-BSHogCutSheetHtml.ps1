function Get-BSHogCutSheetHtml {
    param([psobject]$Order,[string]$Token,[hashtable]$Fields,[string]$Notice,[switch]$ErrorNotice)
    $values = @{}
    foreach ($property in $Order.PSObject.Properties) { $values[$property.Name] = $property.Value }
    if (-not $values.CustomerName) { $values.CustomerName = "$($Order.FirstName) $($Order.LastName)" }
    if (-not $values.Phone) { $values.Phone = $Order.CustomerPhone }
    $selected = if ($Order.SausageChoices) { @(ConvertFrom-Json $Order.SausageChoices) } else { @() }
    foreach ($field in $script:HogSausageFields) { $values[$field] = [int]($field -in $selected) }
    foreach ($cut in @('Sliced','Whole','Halved')) { if ($values["Ham$cut"] -eq 1) { $values.HamCut = $cut } }
    if ($Fields) {
        foreach ($key in $Fields.Keys) { if ($key -notin @('OrderId','HogPortion','SlotDate')) { $values[$key] = $Fields[$key] } }
        foreach ($field in @('NoLoinRoast','NoShoulder') + $script:HogSausageFields) { $values[$field] = [int]$Fields.ContainsKey($field) }
    }
    $replacements = @{}
    foreach ($key in $values.Keys) {
        $value = $values[$key]
        if ($value -is [IFormattable]) { $value = $value.ToString($null,[Globalization.CultureInfo]::InvariantCulture) }
        $replacements[$key] = [Net.WebUtility]::HtmlEncode([string]$value)
    }
    foreach ($field in @('NoLoinRoast','NoShoulder') + $script:HogSausageFields) { $replacements["${field}Checked"] = if ([string]$values[$field] -ceq '1') {'checked'} else {''} }
    $options = @{
        Source=@(@('Custom','Custom'),@('Ours','Ours'));ChopStyle=@(@('Fresh','Pork chops'),@('CuredSmoked','Cured - smoked chops'))
        BaconStyle=@(@('CuredSmoked','Cured - smoked bacon'),@('FreshSide','Freshside'))
        CountryStyleRibs=@(@('1','Yes'),@('0','No, into grind'));SpareRibsStyle=@(@('Slab','Slab'),@('Quartered','Quartered'))
        HamStyle=@(@('CuredSmoked','Cured - smoked'),@('Fresh','Fresh ham netted'));HamCut=@(@('Sliced','Sliced'),@('Whole','Whole'),@('Halved','Cut in 1/2'))
        GroundPork=@(@('1','Ground pork'),@('0','Sausage'))
    }
    foreach ($field in $options.Keys) {
        $html = '<option value="">--</option>'
        foreach ($option in $options[$field]) {
            $checked = if ([string]$values[$field] -ceq $option[0]) {' selected'} else {''}
            $html += "<option value=`"$($option[0])`"$checked>$($option[1])</option>"
        }
        $replacements["${field}Options"] = $html
    }
    $replacements.HalfChecked = if ($Order.HogPortion -eq 'Half') {'checked'} else {''}
    $replacements.WholeChecked = if ($Order.HogPortion -eq 'Whole') {'checked'} else {''}
    $replacements.Action = "/butchershop-cutsheet/$Token"
    $replacements.Csrf = Get-BSCutSheetHash "submit:$Token"
    $replacements.Notice = if ($Notice) {
        $class = if ($ErrorNotice) {'notice error'} else {'notice'}
        "<div class=`"$class`" role=`"alert`">$([Net.WebUtility]::HtmlEncode($Notice))</div>"
    } elseif ($Order.SavedOrderId -and -not $Order.SausageChoices -and ($Order.SausageRegular -or $Order.SausageSweetItalian -or $Order.SausageHotItalian)) {
        '<div class="notice" role="alert">Your older sheet did not store flavor/format pairings. Please select your sausage choices below before resubmitting.</div>'
    } else {''}
    $template = Get-Content -LiteralPath (Join-Path $script:TemplatePath 'HogCutSheet.html') -Raw
    [regex]::Replace($template,'\{\{(\w+)\}\}',[Text.RegularExpressions.MatchEvaluator]{param($match) [string]$replacements[$match.Groups[1].Value]})
}
