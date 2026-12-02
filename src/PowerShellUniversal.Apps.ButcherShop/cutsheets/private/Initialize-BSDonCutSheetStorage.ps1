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
