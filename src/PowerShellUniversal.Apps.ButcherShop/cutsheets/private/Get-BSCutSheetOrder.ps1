function Get-BSCutSheetOrder {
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
SELECT o.OrderId,o.Portion AS BeefPortion,o.SlotDate,c.FirstName,c.LastName,c.Phone AS CustomerPhone,
 s.OrderId AS SavedOrderId,s.CustomerName,s.Phone,s.CallWhenReady,s.HangingWeight,s.SteaksPerPackage,s.SteakThickness,
 s.ArmRoastSizeLbs,s.ChuckRoastSizeLbs,s.RumpRoastSizeLbs,s.TipRoastSizeLbs,
 s.RoundSteaksPerPackage,s.RoundSteakTenderized,s.RoundSteakPlain,s.ShortRibs,s.StewMeat,
 s.BulkGroundPkgSizeLbs,s.Patties,s.PattySize,s.Liver,s.Heart,s.Tongue,s.SoupBones,
 s.SpecialInstructions,d.FairNumber,d.Address
FROM Orders o
JOIN Customers c ON c.CustomerId=o.CustomerId
LEFT JOIN McConnellBeefCutSheets s ON s.OrderId=o.OrderId
LEFT JOIN BSMcConnellBeefDetails d ON d.OrderId=o.OrderId
WHERE $authorization
 AND o.Species='Beef' AND o.SlotShop='McConnell' AND o.Status<>'Cancelled';
"@
}
