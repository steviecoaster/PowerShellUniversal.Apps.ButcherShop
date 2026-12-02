function Get-BSDonCutSheetHtml {
    param([psobject]$Order)
    $sections = Get-BSDonCutSheetSections -Species $Order.Species
    $labels = @{
        AllPlain='All plain'; HalfPlainHalfCubed='Half plain / half cubed'; AllCubed='All cubed'
        PicnicHam='Picnic ham'; Cut='Cut into pieces'; WholeSlab='Whole slab'
        CuredSmoked='Cured & smoked'; FreshLeg='Fresh leg'; CenterSlices='Center slices'; AllSliced='All sliced'
        CubedPorkSteaks='Cubed pork steaks'; FreshSide='Fresh side'; FreshHocks='Fresh hocks'
        SaltPepper='Salt & pepper'; CountryMild='Country mild'; SageHot='Sage hot'
        SweetItalian='Sweet Italian'; HotItalian='Hot Italian'; YesSliced='Yes / sliced'
        BoneIn='Bone-in'; Boneless='Boneless'
    }
    $booleanFields = @('PutHamHocksIntoSausage','SausageBulk','SausageRegularCased','SausageSmallLink')
    $content = [Text.StringBuilder]::new()
    foreach ($section in $sections.GetEnumerator()) {
        $null = $content.Append('<section class="don-section"><h2>' + [Net.WebUtility]::HtmlEncode($section.Key) + '</h2><dl>')
        foreach ($definition in $section.Value) {
            $field, $label = $definition.Split('|', 2)
            $value = $Order.$field
            $text = if ($null -eq $value -or [string]$value -eq '') { 'Not specified' }
                elseif ($field -in $booleanFields) { if ($value -eq 1) { 'Yes' } else { 'No' } }
                elseif (($field -match '(Choice|Style)$' -or $field -eq 'SausageSeasoning') -and $labels.ContainsKey([string]$value)) { $labels[[string]$value] }
                elseif ($value -is [IFormattable]) { $value.ToString($null,[Globalization.CultureInfo]::InvariantCulture) }
                else { [string]$value }
            $null = $content.Append('<div class="don-answer" data-field="' + $field + '"><dt>' +
                [Net.WebUtility]::HtmlEncode($label) + '</dt><dd>' + [Net.WebUtility]::HtmlEncode($text) + '</dd></div>')
        }
        $null = $content.Append('</dl></section>')
    }
    $instructions = if ([string]::IsNullOrWhiteSpace($Order.SpecialInstructions)) { 'Not specified' } else { $Order.SpecialInstructions }
    $null = $content.Append('<section class="don-section"><h2>Special instructions</h2><div class="print-instructions">' +
        [Net.WebUtility]::HtmlEncode($instructions) + '</div></section>')
    $template = Get-Content -LiteralPath (Join-Path $script:TemplatePath 'DonPrintCutSheet.html') -Raw
    $template.Replace('{{Species}}', $Order.Species).Replace('{{Sections}}', $content.ToString())
}
