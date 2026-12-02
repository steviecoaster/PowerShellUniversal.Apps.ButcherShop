function Save-BSBeefCutSheet {
    param([string]$Token, [hashtable]$Values)
    $hash = Get-BSCutSheetHash $Token
    $binding = Get-BSCutSheetLinkCondition
    $columns = @('CustomerName', 'Phone', 'CallWhenReady', 'HangingWeight', 'SteaksPerPackage', 'SteakThickness',
        'ArmRoastSizeLbs', 'ChuckRoastSizeLbs', 'RumpRoastSizeLbs', 'TipRoastSizeLbs', 'RoundSteaksPerPackage',
        'RoundSteakTenderized', 'RoundSteakPlain', 'ShortRibs', 'StewMeat', 'BulkGroundPkgSizeLbs',
        'Patties', 'PattySize', 'Liver', 'Heart', 'Tongue', 'SoupBones', 'SpecialInstructions')
    $sqlValues = foreach ($column in $columns) {
        if ($null -eq $Values[$column]) { 'NULL' }
        elseif ($Values[$column] -is [string]) { ConvertTo-BSSqlText $Values[$column] }
        else { ([IFormattable]$Values[$column]).ToString($null, [Globalization.CultureInfo]::InvariantCulture) }
    }
    $updates = ($columns | ForEach-Object { "$_=excluded.$_" }) -join ','
    $fair = ConvertTo-BSSqlText $Values.FairNumber
    $address = ConvertTo-BSSqlText $Values.Address
    # Recheck link, shop, status and portion under the write lock, not only during page load.
    $saved = @(Invoke-BSSchedulingQuery -Query @"
BEGIN IMMEDIATE;
CREATE TEMP TABLE AuthorizedCutSheet AS
 SELECT o.OrderId,o.Portion FROM BSCutSheetLinks l JOIN Orders o ON o.OrderId=l.OrderId
 WHERE l.TokenHash='$hash' AND l.ExpiresAt>datetime('now') AND $binding
 AND o.Species='Beef' AND o.SlotShop='McConnell' AND o.Status<>'Cancelled';
INSERT INTO McConnellBeefCutSheets(OrderId,BeefPortion,$($columns -join ','))
 SELECT OrderId,Portion,$($sqlValues -join ',') FROM AuthorizedCutSheet WHERE 1
 ON CONFLICT(OrderId) DO UPDATE SET BeefPortion=excluded.BeefPortion,$updates;
INSERT INTO BSMcConnellBeefDetails(OrderId,FairNumber,Address)
 SELECT OrderId,$fair,$address FROM AuthorizedCutSheet WHERE 1
 ON CONFLICT(OrderId) DO UPDATE SET FairNumber=excluded.FairNumber,Address=excluded.Address,UpdatedAt=CURRENT_TIMESTAMP;
SELECT count(*) AS Saved FROM AuthorizedCutSheet;
COMMIT;
"@)
    if ($saved[0].Saved -ne 1) { throw [UnauthorizedAccessException]::new('This link is expired or the booking is no longer eligible.') }
}
