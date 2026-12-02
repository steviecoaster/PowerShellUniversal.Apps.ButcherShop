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
