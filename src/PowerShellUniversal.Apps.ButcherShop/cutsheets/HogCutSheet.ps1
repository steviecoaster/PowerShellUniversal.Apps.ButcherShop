$script:HogSausageFields = @('RegularBulk','RegularBigLinks','RegularSmallLinks','RegularPatties',
    'SweetItalianBulk','SweetItalianBigLinks','HotItalianBulk','HotItalianBigLinks')
$script:HogColumns = @('CustomerName','Phone','HangingWeight','PorkChopsPerPackage','ChopThickness','ChopStyle',
    'LoinRoastSizeLbs','NoLoinRoast','BaconStyle','CountryStyleRibs','SpareRibsStyle','HamStyle','HamSizeLbs',
    'HamSliced','HamWhole','HamHalved','ShoulderRoastSizeLbs','ShoulderSlicesPerPackage','NoShoulder',
    'GroundPork','SausageRegular','SausageSweetItalian','SausageHotItalian','SausageBulk','SausageBigLinks',
    'SausageSmallLinks','SausageQuarterLbPatties','SpecialInstructions')

function Initialize-BSHogCutSheetStorage {
    $null = Invoke-BSSchedulingQuery -Query @'
CREATE TABLE IF NOT EXISTS McConnellHogCutSheets (
 OrderId INTEGER PRIMARY KEY REFERENCES Orders(OrderId) ON DELETE CASCADE,
 CustomerName TEXT,Phone TEXT,HogPortion TEXT NOT NULL CHECK(HogPortion IN ('Whole','Half')),HangingWeight REAL,
 PorkChopsPerPackage INTEGER,ChopThickness TEXT,ChopStyle TEXT CHECK(ChopStyle IN ('Fresh','CuredSmoked')),
 LoinRoastSizeLbs REAL,NoLoinRoast INTEGER DEFAULT 0,
 BaconStyle TEXT CHECK(BaconStyle IN ('CuredSmoked','FreshSide')),CountryStyleRibs INTEGER DEFAULT 0,
 SpareRibsStyle TEXT CHECK(SpareRibsStyle IN ('Slab','Quartered')),HamStyle TEXT CHECK(HamStyle IN ('CuredSmoked','Fresh')),
 HamSizeLbs REAL,HamSliced INTEGER DEFAULT 0,HamWhole INTEGER DEFAULT 0,HamHalved INTEGER DEFAULT 0,
 ShoulderRoastSizeLbs REAL,ShoulderSlicesPerPackage INTEGER,NoShoulder INTEGER DEFAULT 0,
 GroundPork INTEGER DEFAULT 0,SausageRegular INTEGER DEFAULT 0,SausageSweetItalian INTEGER DEFAULT 0,
 SausageHotItalian INTEGER DEFAULT 0,SausageBulk INTEGER DEFAULT 0,SausageBigLinks INTEGER DEFAULT 0,
 SausageSmallLinks INTEGER DEFAULT 0,SausageQuarterLbPatties INTEGER DEFAULT 0,
 SpecialInstructions TEXT,CreatedAt TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE IF NOT EXISTS BSMcConnellHogDetails (
 OrderId INTEGER PRIMARY KEY REFERENCES Orders(OrderId) ON DELETE CASCADE,
 FairNumber TEXT,Source TEXT,SausageChoices TEXT NOT NULL,UpdatedAt TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
'@
}

function Get-BSHogCutSheetOrder {
    param([string]$Token, [ValidateRange(1,[int]::MaxValue)][int]$OrderId)
    if ($PSBoundParameters.ContainsKey('OrderId')) {
        $authorization = "o.OrderId=$OrderId AND o.Status='Confirmed'"
    }
    else {
        if ($Token -cnotmatch '^[a-f0-9]{64}$') { return }
        $hash = Get-BSCutSheetHash $Token
        $binding = Get-BSCutSheetLinkCondition
        $authorization = "EXISTS (SELECT 1 FROM BSCutSheetLinks l WHERE l.OrderId=o.OrderId AND l.TokenHash='$hash' AND l.ExpiresAt>datetime('now') AND $binding)"
    }
    Invoke-BSSchedulingQuery -Query @"
SELECT s.*,s.OrderId AS SavedOrderId,o.OrderId AS AuthorizedOrderId,o.Portion AS BookedPortion,
 o.SlotDate,c.FirstName,c.LastName,c.Phone AS CustomerPhone,d.FairNumber,d.Source,d.SausageChoices
FROM Orders o
JOIN Customers c ON c.CustomerId=o.CustomerId
LEFT JOIN McConnellHogCutSheets s ON s.OrderId=o.OrderId
LEFT JOIN BSMcConnellHogDetails d ON d.OrderId=o.OrderId
WHERE $authorization
 AND o.Species='Hog' AND o.SlotShop='McConnell' AND o.Status<>'Cancelled';
"@ | ForEach-Object {
        $_.OrderId = $_.AuthorizedOrderId
        $_.HogPortion = $_.BookedPortion
        $_
    }
}

function ConvertTo-BSHogCutSheet {
    param([hashtable]$Fields,[ValidateSet('Whole','Half')][string]$Portion)
    $result = @{}
    foreach ($field in @('CustomerName','Phone','FairNumber','ChopThickness','SpecialInstructions')) {
        $value = [string]$Fields[$field]
        $limit = switch ($field) { CustomerName {200} Phone {100} SpecialInstructions {4000} default {80} }
        if ($value.Length -gt $limit) { throw [ArgumentException]::new("$field is too long.") }
        $result[$field] = $value.Trim()
    }
    if (-not $result.CustomerName -or -not $result.Phone) { throw [ArgumentException]::new('Name and phone number are required.') }
    $choices = @{
        Source=@('Custom','Ours');ChopStyle=@('Fresh','CuredSmoked');BaconStyle=@('CuredSmoked','FreshSide')
        SpareRibsStyle=@('Slab','Quartered');HamStyle=@('CuredSmoked','Fresh');HamCut=@('Sliced','Whole','Halved')
        CountryStyleRibs=@('0','1');GroundPork=@('0','1')
    }
    foreach ($field in $choices.Keys) {
        if ([string]$Fields[$field] -cnotin $choices[$field]) { throw [ArgumentException]::new("Choose a valid option for $field.") }
        $result[$field] = $Fields[$field]
    }
    foreach ($field in @('NoLoinRoast','NoShoulder') + $script:HogSausageFields) {
        if ($Fields.ContainsKey($field) -and [string]$Fields[$field] -cne '1') { throw [ArgumentException]::new("Invalid $field choice.") }
        $result[$field] = [int]$Fields.ContainsKey($field)
    }
    foreach ($field in @('HangingWeight','PorkChopsPerPackage','LoinRoastSizeLbs','HamSizeLbs','ShoulderRoastSizeLbs','ShoulderSlicesPerPackage')) {
        $value = [string]$Fields[$field]
        $unused = ($field -eq 'LoinRoastSizeLbs' -and $result.NoLoinRoast) -or
            ($field -in @('ShoulderRoastSizeLbs','ShoulderSlicesPerPackage') -and $result.NoShoulder)
        if ($unused) { $result[$field] = 0; continue }
        if ($field -in @('HangingWeight','HamSizeLbs') -and -not $value.Trim()) { $result[$field] = $null; continue }
        $number = 0d
        $maximum = if ($field -eq 'HangingWeight') {10000} else {100}
        if ($value -notmatch '^\d+(\.\d+)?$' -or
            -not [decimal]::TryParse($value,[Globalization.NumberStyles]::AllowDecimalPoint,[Globalization.CultureInfo]::InvariantCulture,[ref]$number) -or
            $number -gt $maximum) { throw [ArgumentException]::new("Enter a valid number for $field (0-$maximum).") }
        if ($field -like '*PerPackage' -and $number -ne [Math]::Truncate($number)) { throw [ArgumentException]::new("$field must be a whole number.") }
        if ($field -like '*Lbs' -and $number % 0.25 -ne 0) { throw [ArgumentException]::new("$field must use quarter-pound increments.") }
        $result[$field] = $number
    }
    if ($result.PorkChopsPerPackage -gt 0 -and -not $result.ChopThickness) { throw [ArgumentException]::new('Enter chop thickness, or enter zero chops.') }
    if (-not $result.NoLoinRoast -and $result.LoinRoastSizeLbs -le 0) { throw [ArgumentException]::new('Enter loin roast size or select no loin roast.') }
    if (-not $result.NoShoulder -and ($result.ShoulderRoastSizeLbs + $result.ShoulderSlicesPerPackage) -le 0) { throw [ArgumentException]::new('Enter shoulder roast size/slices or select no shoulder.') }
    if ($result.HamStyle -eq 'Fresh' -and ($null -eq $result.HamSizeLbs -or $result.HamSizeLbs -le 0)) { throw [ArgumentException]::new('Enter the size for fresh netted ham.') }
    $selected = @($script:HogSausageFields | Where-Object { $result[$_] -eq 1 })
    if ($Portion -eq 'Half' -and $selected.Count -gt 2) { throw [ArgumentException]::new('For half a hog, choose at most two sausage processing options.') }
    if ($result.GroundPork -eq '1' -and $selected.Count) { throw [ArgumentException]::new('Choose ground pork OR sausage, not both.') }
    if ($result.GroundPork -eq '0' -and -not $selected.Count) { throw [ArgumentException]::new('Choose at least one sausage option or ground pork.') }
    foreach ($cut in @('Sliced','Whole','Halved')) { $result["Ham$cut"] = [int]($result.HamCut -eq $cut) }
    $result.SausageRegular = [int](@($selected | Where-Object { $_ -like 'Regular*' }).Count -gt 0)
    $result.SausageSweetItalian = [int](@($selected | Where-Object { $_ -like 'SweetItalian*' }).Count -gt 0)
    $result.SausageHotItalian = [int](@($selected | Where-Object { $_ -like 'HotItalian*' }).Count -gt 0)
    foreach ($format in @('Bulk','BigLinks','SmallLinks')) { $result["Sausage$format"] = [int](@($selected | Where-Object { $_ -like "*$format" }).Count -gt 0) }
    $result.SausageQuarterLbPatties = $result.RegularPatties
    $result.SausageChoices = ConvertTo-Json -InputObject $selected -Compress
    $result
}

function Save-BSHogCutSheet {
    param([string]$Token,[hashtable]$Values)
    $hash = Get-BSCutSheetHash $Token
    $binding = Get-BSCutSheetLinkCondition
    $sqlValues = foreach ($column in $script:HogColumns) {
        if ($null -eq $Values[$column]) {'NULL'}
        elseif ($Values[$column] -is [string]) { ConvertTo-BSSqlText $Values[$column] }
        else { ([IFormattable]$Values[$column]).ToString($null,[Globalization.CultureInfo]::InvariantCulture) }
    }
    $updates = ($script:HogColumns | ForEach-Object {"$_=excluded.$_"}) -join ','
    $fair = ConvertTo-BSSqlText $Values.FairNumber
    $source = ConvertTo-BSSqlText $Values.Source
    $sausage = ConvertTo-BSSqlText $Values.SausageChoices
    $count = @(ConvertFrom-Json $Values.SausageChoices).Count
    $saved = @(Invoke-BSSchedulingQuery -Query @"
BEGIN IMMEDIATE;
CREATE TEMP TABLE AuthorizedHog AS SELECT o.OrderId,o.Portion FROM BSCutSheetLinks l JOIN Orders o ON o.OrderId=l.OrderId
 WHERE l.TokenHash='$hash' AND l.ExpiresAt>datetime('now') AND $binding AND o.Species='Hog'
 AND o.SlotShop='McConnell' AND o.Status<>'Cancelled' AND (o.Portion='Whole' OR $count<=2);
INSERT INTO McConnellHogCutSheets(OrderId,HogPortion,$($script:HogColumns -join ','))
 SELECT OrderId,Portion,$($sqlValues -join ',') FROM AuthorizedHog WHERE 1
 ON CONFLICT(OrderId) DO UPDATE SET HogPortion=excluded.HogPortion,$updates;
INSERT INTO BSMcConnellHogDetails(OrderId,FairNumber,Source,SausageChoices)
 SELECT OrderId,$fair,$source,$sausage FROM AuthorizedHog WHERE 1
 ON CONFLICT(OrderId) DO UPDATE SET FairNumber=excluded.FairNumber,Source=excluded.Source,
 SausageChoices=excluded.SausageChoices,UpdatedAt=CURRENT_TIMESTAMP;
SELECT count(*) AS Saved FROM AuthorizedHog;
COMMIT;
"@)
    if ($saved[0].Saved -ne 1) { throw [UnauthorizedAccessException]::new('This link is expired or the booking has changed. Reopen your link.') }
}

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
    $template = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'HogCutSheet.html') -Raw
    [regex]::Replace($template,'\{\{(\w+)\}\}',[Text.RegularExpressions.MatchEvaluator]{param($match) [string]$replacements[$match.Groups[1].Value]})
}
