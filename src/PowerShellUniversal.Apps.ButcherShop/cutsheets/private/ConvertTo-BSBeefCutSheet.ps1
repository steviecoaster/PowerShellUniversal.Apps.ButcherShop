function ConvertTo-BSBeefCutSheet {
    param([hashtable]$Fields)
    $result = @{}
    foreach ($field in @('CustomerName', 'Phone', 'FairNumber', 'Address', 'SteakThickness', 'SpecialInstructions')) {
        $value = [string]$Fields[$field]
        $limit = switch ($field) { CustomerName { 200 } Phone { 100 } Address { 500 } SpecialInstructions { 4000 } default { 80 } }
        if ($value.Length -gt $limit) { throw [ArgumentException]::new("$field is too long.") }
        $result[$field] = $value.Trim()
    }
    if (-not $result.CustomerName -or -not $result.Phone) { throw [ArgumentException]::new('Name and phone number are required.') }
    foreach ($field in @('SteaksPerPackage', 'RoundSteaksPerPackage', 'ArmRoastSizeLbs', 'ChuckRoastSizeLbs', 'RumpRoastSizeLbs', 'TipRoastSizeLbs', 'BulkGroundPkgSizeLbs', 'HangingWeight')) {
        $value = [string]$Fields[$field]
        if ($field -eq 'HangingWeight' -and -not $value.Trim()) { $result[$field] = $null; continue }
        $number = 0d
        if ($value -notmatch '^\d+(\.\d+)?$' -or
            -not [decimal]::TryParse($value, [Globalization.NumberStyles]::AllowDecimalPoint, [Globalization.CultureInfo]::InvariantCulture, [ref]$number)) {
            throw [ArgumentException]::new("Enter a valid number for $field; use zero for cuts you want ground.")
        }
        $maximum = if ($field -eq 'HangingWeight') { 10000 } else { 100 }
        if ($number -lt 0 -or $number -gt $maximum) { throw [ArgumentException]::new("$field is outside the allowed range.") }
        if ($field -like '*PerPackage' -and $number -ne [Math]::Truncate($number)) { throw [ArgumentException]::new("$field must be a whole number.") }
        if ($field -like '*Lbs' -and $number % 0.25 -ne 0) { throw [ArgumentException]::new("$field must use quarter-pound increments.") }
        $result[$field] = $number
    }
    if ($result.BulkGroundPkgSizeLbs -lt 0.25) { throw [ArgumentException]::new('Ground beef package size must be at least 0.25 lb.') }
    if ($result.SteaksPerPackage -gt 0 -and -not $result.SteakThickness) { throw [ArgumentException]::new('Enter steak thickness, or set steaks per package to zero.') }
    foreach ($field in @('CallWhenReady', 'ShortRibs', 'StewMeat', 'Patties', 'Liver', 'Heart', 'Tongue', 'SoupBones')) {
        if ([string]$Fields[$field] -cnotin @('0', '1')) { throw [ArgumentException]::new("Choose Yes or No for $field.") }
        $result[$field] = [int]$Fields[$field]
    }
    foreach ($field in @('RoundSteakTenderized', 'RoundSteakPlain')) {
        if ($Fields.ContainsKey($field) -and [string]$Fields[$field] -cne '1') { throw [ArgumentException]::new("Invalid $field choice.") }
        $result[$field] = [int]$Fields.ContainsKey($field)
    }
    if ($result.RoundSteaksPerPackage -gt 0 -and -not ($result.RoundSteakTenderized -or $result.RoundSteakPlain)) {
        throw [ArgumentException]::new('Choose tenderized and/or plain for round steaks, or enter zero packages.')
    }
    $result.PattySize = if ($result.Patties) {
        if ([string]$Fields.PattySize -cnotin @('1/4', '1/2')) { throw [ArgumentException]::new('Choose a patty size.') }
        $Fields.PattySize
    } else { $null }
    $result
}
