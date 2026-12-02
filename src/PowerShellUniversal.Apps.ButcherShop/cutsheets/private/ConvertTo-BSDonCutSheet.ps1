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
