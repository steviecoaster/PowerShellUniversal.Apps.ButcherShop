function Get-BSHogCutSheetOrder {
    param([string]$Token, [ValidateRange(1,[int]::MaxValue)][int]$OrderId)
    if ($PSBoundParameters.ContainsKey('OrderId')) {
        $authorization = "o.OrderId=$OrderId AND o.Status='Confirmed'"
    }
    else {
        if ($Token -cnotmatch '^[a-f0-9]{64}$') { return }
        $hash = Get-BSCutSheetHash $Token
        $binding = Get-BSCutSheetLinkCondition
        $authorization = "EXISTS (SELECT 1 FROM BSCutSheetLinks l WHERE l.OrderId=o.OrderId AND l.TokenHash='$hash' AND l.ExpiresAt>datetime('now') AND $binding)"
    }
    Invoke-BSSchedulingQuery -Query @"
SELECT s.*,s.OrderId AS SavedOrderId,o.OrderId AS AuthorizedOrderId,o.Portion AS BookedPortion,
 o.SlotDate,c.FirstName,c.LastName,c.Phone AS CustomerPhone,d.FairNumber,d.Source,d.SausageChoices
FROM Orders o
JOIN Customers c ON c.CustomerId=o.CustomerId
LEFT JOIN McConnellHogCutSheets s ON s.OrderId=o.OrderId
LEFT JOIN BSMcConnellHogDetails d ON d.OrderId=o.OrderId
WHERE $authorization
 AND o.Species='Hog' AND o.SlotShop='McConnell' AND o.Status<>'Cancelled';
"@ | ForEach-Object {
        $_.OrderId = $_.AuthorizedOrderId
        $_.HogPortion = $_.BookedPortion
        $_
    }
}
