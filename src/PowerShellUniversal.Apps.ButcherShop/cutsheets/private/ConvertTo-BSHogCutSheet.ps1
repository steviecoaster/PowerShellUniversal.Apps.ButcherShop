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
