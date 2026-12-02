function ConvertTo-BSSqlText {
    param([AllowNull()][string]$Value)
    "'" + $Value.Replace("'", "''") + "'"
}
