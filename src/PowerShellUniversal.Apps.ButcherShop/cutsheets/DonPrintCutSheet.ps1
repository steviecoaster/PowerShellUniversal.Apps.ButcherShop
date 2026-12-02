function Get-BSDonCutSheetOrder {
    param([ValidateRange(1,[int]::MaxValue)][int]$OrderId, [string]$Token)
    $authorization = if ($PSBoundParameters.ContainsKey('Token')) {
        if ($Token -cnotmatch '^[a-f0-9]{64}$') { return }
        $hash = Get-BSCutSheetHash $Token
        $binding = Get-BSCutSheetLinkCondition
        "EXISTS (SELECT 1 FROM BSCutSheetLinks l WHERE l.OrderId=o.OrderId AND l.TokenHash='$hash' AND l.ExpiresAt>datetime('now') AND $binding) AND o.Status<>'Cancelled'"
    } else { "o.OrderId=$OrderId AND o.Status='Confirmed'" }
    $order = Invoke-BSSchedulingQuery -Query "SELECT o.OrderId,o.Species,o.Portion,o.SlotDate,c.FirstName,c.LastName,c.Phone AS CustomerPhone FROM Orders o JOIN Customers c ON c.CustomerId=o.CustomerId WHERE $authorization AND o.SlotShop='Don' AND o.Species IN ('Beef','Hog');"
    if (-not $order) { return }
    $table = if ($order.Species -eq 'Beef') { 'DonBeefCutSheets' } else { 'DonPorkCutSheets' }
    $sheet = Invoke-BSSchedulingQuery -Query "SELECT * FROM $table WHERE OrderId=$($order.OrderId);"
    $values = [ordered]@{}
    if ($sheet) {
        foreach ($property in $sheet.PSObject.Properties) { $values[$property.Name] = $property.Value }
    }
    $values.OrderId = $order.OrderId
    $values.SavedOrderId = if ($sheet) { $order.OrderId } else { $null }
    $values.Species = $order.Species
    $values.SlotDate = $order.SlotDate
    $values.BeefPortion = $order.Portion
    $values.HogPortion = $order.Portion
    $values.FirstName = $order.FirstName
    $values.LastName = $order.LastName
    $values.CustomerPhone = $order.CustomerPhone
    if ($order.Species -eq 'Beef') {
        $detailsTable = Invoke-BSSchedulingQuery -Query "SELECT name FROM sqlite_master WHERE type='table' AND name='BSDonBeefDetails';"
        if ($detailsTable) {
            $detail = Invoke-BSSchedulingQuery -Query "SELECT ArmEnglishRoastBoneChoice FROM BSDonBeefDetails WHERE OrderId=$($order.OrderId);"
            $values.ArmEnglishRoastBoneChoice = $detail.ArmEnglishRoastBoneChoice
        }
    }
    [pscustomobject]$values
}

function Get-BSDonCutSheetSections {
    param([ValidateSet('Beef','Hog')][string]$Species)
    if ($Species -eq 'Beef') {
        [ordered]@{
            'Customer' = @(
                'CutFor|Cut for', 'Phone|Phone', 'BeefFrom|Beef from', 'CircleChoice|Beef liver / heart / tongue selections'
            )
            'Rib and shoulder cuts' = @(
                'RibSteakThicknessIn|Rib steak thickness (in)', 'RibSteakPerPackage|Rib steaks per package',
                'RibEyeThicknessIn|Rib-eye thickness (in)', 'RibEyePerPackage|Rib-eyes per package',
                'RibRoastChoice|Rib roast', 'RibRoastLbsPerRoast|Rib roast (lb each)',
                'ChuckRoastLbsPerRoast|Chuck roast (lb each)', 'ArmEnglishRoastLbsPerRoast|Arm / English roast (lb each)',
                'ArmEnglishRoastBoneChoice|Arm / English roast bone',
                'BeefShortRibsChoice|Short ribs', 'BeefShortRibsLbsPerPackage|Short ribs (lb per package)',
                'BeefShortRibsPackagesWanted|Short rib packages wanted'
            )
            'Loin and round cuts' = @(
                'TBoneThicknessIn|T-bone thickness (in)', 'TBonePerPackage|T-bones per package',
                'PorterhouseThicknessIn|Porterhouse thickness (in)', 'PorterhousePerPackage|Porterhouse per package',
                'SirloinThicknessIn|Sirloin thickness (in)', 'SirloinPerPackage|Sirloin per package',
                'RoundTipChoice|Round tip', 'RoundTipRoastLbsEach|Round tip roast (lb each)',
                'RoundTipSteakThicknessIn|Round tip steak thickness (in)', 'RoundTipSteakPerPackage|Round tip steaks per package',
                'RoundSteakChoice|Round steak', 'RoundSteakThicknessIn|Round steak thickness (in)',
                'PlainRoundSteakWholePerPackage|Whole plain round steaks per package',
                'PlainRoundSteakHalfPerPackage|Half plain round steaks per package',
                'CubedSteakServingSizePerPackage|Cubed steak servings per package',
                'TopRoundLbsPerRoast|Top round roast (lb each)', 'BottomRoundLbsPerRoast|Bottom round roast (lb each)',
                'EyeOfRoundLbsPerRoast|Eye of round roast (lb each)', 'RumpRoastChoice|Rump roast',
                'RumpRoastLbsPerRoast|Rump roast (lb each)', 'PotRoastChoice|Pot roast', 'PotRoastLbsPerRoast|Pot roast (lb each)'
            )
            'Trim, ground beef and extras' = @(
                'StewMeatChoice|Stew meat', 'StewMeatLbsPerPackage|Stew meat (lb per package)', 'StewMeatTotalPackages|Stew meat packages',
                'SoupBoilingBonesChoice|Soup / boiling bones', 'SoupBoilingBonesTotalPackages|Soup / boiling bone packages',
                'PlateBoilChoice|Plate boil', 'PlateBoilTotalPackages|Plate boil packages',
                'ShankCrossCutChoice|Cross-cut shank', 'ShankCrossCutTotalPackages|Cross-cut shank packages',
                'GroundBeefLbsPerPackage|Ground beef (lb per package)', 'PattiesPerPackage|Patties per package',
                'HowMuchMadeInPattiesLbs|Total made into patties (lb)'
            )
        }
    }
    else {
        [ordered]@{
            'Customer' = @('CutFor|Cut for', 'Phone|Phone', 'PorkFrom|Pork from', 'HogChoice|Saved sheet portion')
            'Chops, loin, shoulder and ribs' = @(
                'PorkChopsThicknessIn|Chop thickness (in)', 'PorkChopsPerPackage|Chops per package',
                'PorkLoinRoastLbsPerRoast|Loin roast (lb each)', 'ShoulderChoice|Shoulder',
                'ShoulderRoastsLbsPerRoast|Shoulder roast (lb each)', 'ShoulderSteaksThicknessIn|Shoulder steak thickness (in)',
                'ShoulderSteaksPerPackage|Shoulder steaks per package', 'PicnicHamWholeHalfSliced|Picnic ham',
                'SpareRibsChoice|Spare ribs', 'SpareRibsLbsPerCut|Spare ribs (lb per cut)',
                'SpareRibsPiecesPerPackage|Spare rib pieces per package', 'SpareRibsWholeSlabPerPackage|Whole slabs per package'
            )
            'Hams, fresh leg, bacon and hocks' = @(
                'HamChoice|Ham', 'CuredHamPortion|Cured ham portion', 'CuredHamSliceStyle|Cured ham slicing',
                'CuredHamSlicesPerPackage|Cured ham slices per package', 'FreshLegPortion|Fresh leg portion',
                'FreshLegCutIntoRoastsLbs|Fresh leg roast (lb each)', 'FreshLegProcessStyle|Fresh leg processing',
                'FreshLegSlicesOrSteaksPerPackage|Fresh leg slices / steaks per package', 'BaconChoice|Bacon',
                'BaconLbsPerPackage|Bacon (lb per package)', 'BaconSliceThickness|Bacon thickness',
                'HamHocksChoice|Ham hocks', 'PutHamHocksIntoSausage|Put ham hocks into sausage'
            )
            'Sausage and organs' = @(
                'SausageSeasoning|Sausage seasoning', 'SausageBulk|Bulk sausage', 'SausageBulkLbsPerPackage|Bulk sausage (lb per package)',
                'SausageRegularCased|Regular cased sausage', 'SausageRegularCasedLbsPerPackage|Regular cased sausage (lb per package)',
                'SausageSmallLink|Small links', 'SausageSmallLinkLbsPerPackage|Small links (lb per package)',
                'SausageNotes|Sausage notes', 'LiverChoice|Liver', 'HeartChoice|Heart', 'TongueChoice|Tongue'
            )
        }
    }
}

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
    $template = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'DonPrintCutSheet.html') -Raw
    $template.Replace('{{Species}}', $Order.Species).Replace('{{Sections}}', $content.ToString())
}
