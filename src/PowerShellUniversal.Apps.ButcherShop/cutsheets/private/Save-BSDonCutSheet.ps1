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
