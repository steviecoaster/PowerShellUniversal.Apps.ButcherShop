function ConvertFrom-BSCutSheetForm {
    param([string]$Body)
    if ([Text.Encoding]::UTF8.GetByteCount($Body) -gt 32768) { throw [ArgumentException]::new('The form is too large.') }
    $fields = @{}
    foreach ($pair in $Body.Split('&', [StringSplitOptions]::RemoveEmptyEntries)) {
        $parts = $pair.Split('=', 2)
        $name = [Net.WebUtility]::UrlDecode($parts[0])
        if ($fields.ContainsKey($name)) { throw [ArgumentException]::new('Duplicate form fields are not accepted.') }
        $fields[$name] = if ($parts.Count -gt 1) { [Net.WebUtility]::UrlDecode($parts[1]) } else { '' }
    }
    $fields
}
