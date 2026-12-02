function Get-BSDonCutSheetFields {
    param([ValidateSet('Beef','Hog')][string]$Species)
    $choices = @{
        RibRoastChoice=@('Yes','No'); BeefShortRibsChoice=@('None','Some'); RoundTipChoice=@('Roast','Steaks','Both','None')
        RoundSteakChoice=@('AllPlain','HalfPlainHalfCubed','AllCubed'); RumpRoastChoice=@('Yes','None'); PotRoastChoice=@('Yes','None')
        StewMeatChoice=@('No','Yes'); SoupBoilingBonesChoice=@('No','Yes'); PlateBoilChoice=@('No','Yes'); ShankCrossCutChoice=@('No','Yes')
        ArmEnglishRoastBoneChoice=@('BoneIn','Boneless')
        ShoulderChoice=@('Roasts','Steaks','PicnicHam','None'); PicnicHamWholeHalfSliced=@('Whole','Half','Sliced')
        SpareRibsChoice=@('Cut','WholeSlab'); HamChoice=@('CuredSmoked','FreshLeg','None')
        CuredHamPortion=@('Whole','Half','Quartered'); CuredHamSliceStyle=@('CenterSlices','AllSliced','None')
        FreshLegPortion=@('Whole','Half','Quartered'); FreshLegProcessStyle=@('CenterSlices','AllSliced','CubedPorkSteaks','None')
        BaconChoice=@('CuredSmoked','FreshSide','None'); BaconSliceThickness=@('Thick','Medium','Thin')
        HamHocksChoice=@('CuredSmoked','FreshHocks','None'); SausageSeasoning=@('Plain','SaltPepper','CountryMild','SageHot','SweetItalian','HotItalian','None')
        LiverChoice=@('YesSliced','No','Yes'); HeartChoice=@('Yes','No'); TongueChoice=@('Yes','No')
        PutHamHocksIntoSausage=@('0','1'); SausageBulk=@('0','1'); SausageRegularCased=@('0','1'); SausageSmallLink=@('0','1')
    }
    $positiveCounts = @('RibSteakPerPackage','RibEyePerPackage','TBonePerPackage','PorterhousePerPackage','SirloinPerPackage',
        'RoundTipSteakPerPackage','PattiesPerPackage','PorkChopsPerPackage','ShoulderSteaksPerPackage',
        'SpareRibsPiecesPerPackage','CuredHamSlicesPerPackage','FreshLegSlicesOrSteaksPerPackage')
    $sections = Get-BSDonCutSheetSections -Species $Species
    foreach ($section in $sections.GetEnumerator()) {
        foreach ($definition in $section.Value) {
            $field,$label = $definition.Split('|',2)
            if ($field -eq 'HogChoice') { continue }
            $type = if ($choices.ContainsKey($field)) { 'Choice' }
                elseif ($field -match 'PerPackage$|PackagesWanted$|TotalPackages$') { 'Integer' }
                elseif ($field -match 'ThicknessIn$|Lbs') { 'Decimal' }
                else { 'Text' }
            [pscustomobject]@{Name=$field;Label=$label;Section=$section.Key;Type=$type;Choices=$choices[$field];Minimum=[int]($field -in $positiveCounts)}
        }
    }
    [pscustomobject]@{Name='SpecialInstructions';Label='Special instructions';Section='Special instructions';Type='Text';Choices=$null;Minimum=0}
}

function Initialize-BSDonCutSheetStorage {
    foreach ($species in @('Beef','Hog')) {
        $table = if ($species -eq 'Beef') { 'DonBeefCutSheets' } else { 'DonPorkCutSheets' }
        $idColumn = if ($species -eq 'Beef') { 'DonBeefCutSheetId' } else { 'DonPorkCutSheetId' }
        $columns = foreach ($field in (Get-BSDonCutSheetFields $species | Where-Object Name -ne ArmEnglishRoastBoneChoice)) {
            $sqlType = if ($field.Type -eq 'Integer' -or ($field.Type -eq 'Choice' -and '0' -in $field.Choices)) {'INTEGER'}
                elseif ($field.Type -eq 'Decimal') {'REAL'}
                else {'TEXT'}
            $constraint = if ($field.Choices) { " CHECK($($field.Name) IN ($(($field.Choices | ForEach-Object { ConvertTo-BSSqlText $_ }) -join ',')))" }
                elseif ($field.Minimum -eq 1) { " CHECK($($field.Name) IS NULL OR $($field.Name)>=1)" }
                else { '' }
            "$($field.Name) $sqlType$constraint"
        }
        if ($species -eq 'Hog') { $columns += "HogChoice TEXT CHECK(HogChoice IN ('Whole','Half'))" }
        $null = Invoke-BSSchedulingQuery -Query "CREATE TABLE IF NOT EXISTS $table ($idColumn INTEGER PRIMARY KEY AUTOINCREMENT,OrderId INTEGER NOT NULL UNIQUE REFERENCES Orders(OrderId) ON DELETE CASCADE,$($columns -join ','),CreatedAt TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP);"
    }
    $null = Invoke-BSSchedulingQuery -Query @'
CREATE TABLE IF NOT EXISTS BSDonBeefDetails (
 OrderId INTEGER PRIMARY KEY REFERENCES Orders(OrderId) ON DELETE CASCADE,
 ArmEnglishRoastBoneChoice TEXT CHECK(ArmEnglishRoastBoneChoice IN ('BoneIn','Boneless')),
 UpdatedAt TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
'@
}

function New-BSDonBeefCutSheetLink {
    [CmdletBinding()]
    param([Parameter(Mandatory)][ValidateRange(1,[int]::MaxValue)][int]$OrderId, [uri]$BaseUrl='https://psu.willywonka.dev')
    New-BSCutSheetLink -OrderId $OrderId -BaseUrl $BaseUrl -Species Beef -Shop Don
}

function New-BSDonHogCutSheetLink {
    [CmdletBinding()]
    param([Parameter(Mandatory)][ValidateRange(1,[int]::MaxValue)][int]$OrderId, [uri]$BaseUrl='https://psu.willywonka.dev')
    New-BSCutSheetLink -OrderId $OrderId -BaseUrl $BaseUrl -Species Hog -Shop Don
}

function ConvertTo-BSDonCutSheet {
    param([hashtable]$Fields, [ValidateSet('Beef','Hog')][string]$Species)
    $result=@{}
    foreach ($field in (Get-BSDonCutSheetFields $Species)) {
        $value = [string]$Fields[$field.Name]
        if ($field.Type -eq 'Choice') {
            if ($value -and $value -cnotin $field.Choices) { throw [ArgumentException]::new("Choose a valid option for $($field.Label).") }
            $result[$field.Name] = if ($value) { $value } else { $null }
        }
        elseif ($field.Type -in @('Integer','Decimal')) {
            if (-not $value.Trim()) { $result[$field.Name]=$null; continue }
            $number=0d
            if ($value -notmatch '^\d+(\.\d+)?$' -or
                -not [decimal]::TryParse($value,[Globalization.NumberStyles]::AllowDecimalPoint,[Globalization.CultureInfo]::InvariantCulture,[ref]$number) -or
                $number -lt $field.Minimum -or $number -gt 10000 -or
                ($field.Type -eq 'Integer' -and $number -ne [Math]::Truncate($number))) {
                throw [ArgumentException]::new("Enter a valid $($field.Label) (minimum $($field.Minimum)), or leave it blank for not specified.")
            }
            $result[$field.Name]=$number
        }
        else {
            $limit = if ($field.Name -in @('SpecialInstructions','SausageNotes')) {4000} else {200}
            if ($value.Length -gt $limit) { throw [ArgumentException]::new("$($field.Label) is too long.") }
            $result[$field.Name]=$value.Trim()
        }
    }
    if (-not $result.CutFor -or -not $result.Phone) { throw [ArgumentException]::new('Name and phone number are required.') }
    $organFields = [ordered]@{OrganLiver='Beef Liver';OrganHeart='Beef Heart';OrganTongue='Beef Tongue';OrganNone='None'}
    if ($Species -eq 'Beef' -and @($organFields.Keys | Where-Object {$Fields.ContainsKey($_)}).Count) {
        $selected = foreach($key in $organFields.Keys) {
            if ($Fields.ContainsKey($key)) {
                if ([string]$Fields[$key] -cne '1') { throw [ArgumentException]::new('Invalid organ selection.') }
                $organFields[$key]
            }
        }
        $result.CircleChoice = $selected -join ','
    }
    if ($Species -eq 'Beef' -and $result.CircleChoice) {
        $organs=@($result.CircleChoice.Split(',') | ForEach-Object {$_.Trim()})
        if (@($organs | Where-Object {$_ -cnotin @('Beef Liver','Beef Heart','Beef Tongue','None')}).Count -or
            @($organs | Select-Object -Unique).Count -ne $organs.Count -or ($organs -contains 'None' -and $organs.Count -gt 1)) {
            throw [ArgumentException]::new('Select valid beef organs, or None by itself.')
        }
        $result.CircleChoice = $organs -join ','
    }
    $result
}

function Save-BSDonCutSheet {
    param([string]$Token, [hashtable]$Values, [ValidateSet('Beef','Hog')][string]$Species)
    $hash=Get-BSCutSheetHash $Token
    $binding=Get-BSCutSheetLinkCondition
    $table=if ($Species -eq 'Beef') {'DonBeefCutSheets'} else {'DonPorkCutSheets'}
    $columns=@((Get-BSDonCutSheetFields $Species | Where-Object Name -ne ArmEnglishRoastBoneChoice).Name)
    $sqlValues=foreach($column in $columns) {
        if ($null -eq $Values[$column]) {'NULL'}
        elseif ($Values[$column] -is [string]) {ConvertTo-BSSqlText $Values[$column]}
        else {([IFormattable]$Values[$column]).ToString($null,[Globalization.CultureInfo]::InvariantCulture)}
    }
    $updates=($columns | ForEach-Object {"$_=excluded.$_"}) -join ','
    if ($Species -eq 'Hog') { $columns+='HogChoice'; $sqlValues+='Portion'; $updates+=',HogChoice=excluded.HogChoice' }
    $details = if ($Species -eq 'Beef') {
        $bone = if ($null -eq $Values.ArmEnglishRoastBoneChoice) {'NULL'} else {ConvertTo-BSSqlText $Values.ArmEnglishRoastBoneChoice}
        "INSERT INTO BSDonBeefDetails(OrderId,ArmEnglishRoastBoneChoice) SELECT OrderId,$bone FROM AuthorizedDon WHERE 1 ON CONFLICT(OrderId) DO UPDATE SET ArmEnglishRoastBoneChoice=excluded.ArmEnglishRoastBoneChoice,UpdatedAt=CURRENT_TIMESTAMP;"
    } else {''}
    $saved=@(Invoke-BSSchedulingQuery -Query @"
BEGIN IMMEDIATE;
CREATE TEMP TABLE AuthorizedDon AS SELECT o.OrderId,o.Portion FROM BSCutSheetLinks l JOIN Orders o ON o.OrderId=l.OrderId
 WHERE l.TokenHash='$hash' AND l.ExpiresAt>datetime('now') AND $binding AND o.SlotShop='Don' AND o.Species='$Species' AND o.Status<>'Cancelled';
INSERT INTO $table(OrderId,$($columns -join ',')) SELECT OrderId,$($sqlValues -join ',') FROM AuthorizedDon WHERE 1
 ON CONFLICT(OrderId) DO UPDATE SET $updates;
$details
SELECT count(*) AS Saved FROM AuthorizedDon;
COMMIT;
"@)
    if ($saved[0].Saved -ne 1) { throw [UnauthorizedAccessException]::new('This link is expired or the booking is no longer eligible.') }
}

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
    $template=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'DonPrintCutSheet.html') -Raw
    $template.Replace('{{Species}}',$Order.Species).Replace('{{Sections}}',$form)
}
