function Get-BSDonCutSheetFormHtml {
    param([psobject]$Order,[string]$Token,[hashtable]$Fields,[string]$Notice,[switch]$ErrorNotice)
    $values=@{}
    foreach($property in $Order.PSObject.Properties) {$values[$property.Name]=$property.Value}
    if (-not $Order.SavedOrderId) { $values.CutFor="$($Order.FirstName) $($Order.LastName)"; $values.Phone=$Order.CustomerPhone }
    if ($Fields) {foreach($key in $Fields.Keys) {$values[$key]=$Fields[$key]}}
    $content=[Text.StringBuilder]::new()
    $currentSection=''
    foreach($field in (Get-BSDonCutSheetFields $Order.Species)) {
        if ($field.Section -ne $currentSection) {
            if ($currentSection) {$null=$content.Append('</div></section>')}
            $currentSection=$field.Section
            $null=$content.Append('<section class="don-section"><h2>'+[Net.WebUtility]::HtmlEncode($currentSection)+'</h2><div class="don-form-grid">')
        }
        $value=$values[$field.Name]
        if ($value -is [IFormattable]) {$value=$value.ToString($null,[Globalization.CultureInfo]::InvariantCulture)}
        $encoded=[Net.WebUtility]::HtmlEncode([string]$value)
        $label=[Net.WebUtility]::HtmlEncode($field.Label)
        $name=$field.Name
        $control=if ($name -eq 'CircleChoice') {
            $organs=[ordered]@{OrganLiver='Beef Liver';OrganHeart='Beef Heart';OrganTongue='Beef Tongue';OrganNone='None'}
            $boxes=foreach($organ in $organs.GetEnumerator()) {
                $checked=if($Fields) {
                    if($Fields.ContainsKey($organ.Key)) {' checked'} else {''}
                } elseif($organ.Value -in @(([string]$value).Split(',') | ForEach-Object {$_.Trim()})) {' checked'} else {''}
                "<label><input type=`"checkbox`" name=`"$($organ.Key)`" value=`"1`"$checked> $($organ.Value)</label>"
            }
            '<span class="don-organs">'+($boxes -join '')+'</span>'
        }
        elseif ($field.Type -eq 'Choice') {
            $options='<option value="">Not specified</option>'
            foreach($choice in $field.Choices) {
                $selected=if ([string]$value -ceq $choice) {' selected'} else {''}
                $friendly=if ($choice -eq '0') {'No'} elseif ($choice -eq '1') {'Yes'} else { [regex]::Replace($choice,'(?<=[a-z])(?=[A-Z])',' ') }
                $options+="<option value=`"$choice`"$selected>$([Net.WebUtility]::HtmlEncode($friendly))</option>"
            }
            "<select name=`"$name`">$options</select>"
        }
        elseif($name -in @('SpecialInstructions','SausageNotes')) {"<textarea name=`"$name`" maxlength=`"4000`" rows=`"3`">$encoded</textarea>"}
        elseif($field.Type -in @('Integer','Decimal')) {
            $step=if($field.Type -eq 'Integer') {'1'} else {'any'}
            "<input name=`"$name`" type=`"number`" min=`"$($field.Minimum)`" max=`"10000`" step=`"$step`" value=`"$encoded`">"
        }
        else {
            $required=if($name -in @('CutFor','Phone')) {' required'} else {''}
            "<input name=`"$name`" maxlength=`"200`" value=`"$encoded`"$required>"
        }
        if ($name -eq 'CircleChoice') { $fieldLabel="<span>$label</span>" }
        else {
            $fieldLabel="<label for=`"don-$name`">$label</label>"
            $control=$control.Replace("name=`"$name`"","id=`"don-$name`" name=`"$name`"")
        }
        $null=$content.Append("<div class=`"don-form-field`">$fieldLabel$control</div>")
    }
    $null=$content.Append('</div></section>')
    $portion=if($Order.Species -eq 'Beef') {$Order.BeefPortion} else {$Order.HogPortion}
    $summary=[Net.WebUtility]::HtmlEncode("Order #$($Order.OrderId) | $portion $($Order.Species.ToLowerInvariant()) | $($Order.SlotDate). Portion is fixed to your booking.")
    $noticeHtml=if($Notice) {
        $class=if($ErrorNotice) {'notice error'} else {'notice'}
        "<div class=`"$class`" role=`"alert`">$([Net.WebUtility]::HtmlEncode($Notice))</div>"
    } else {''}
    $csrf=Get-BSCutSheetHash "submit:$Token"
    $form="$noticeHtml<p class=`"order`">$summary</p><p class=`"form-note`">Leave unused numeric fields blank. Blank means not specified, not a request to grind a cut.</p><form method=`"post`" action=`"/butchershop-cutsheet/$Token`"><input type=`"hidden`" name=`"csrf`" value=`"$csrf`">$content<div class=`"actions`"><button type=`"submit`">Submit Cut Sheet</button></div></form>"
    $template=Get-Content -LiteralPath (Join-Path $script:TemplatePath 'DonPrintCutSheet.html') -Raw
    $template.Replace('{{Species}}',$Order.Species).Replace('{{Sections}}',$form)
}
