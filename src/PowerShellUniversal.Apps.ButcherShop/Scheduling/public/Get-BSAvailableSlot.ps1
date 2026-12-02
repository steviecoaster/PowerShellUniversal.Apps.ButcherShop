function Get-BSAvailableSlot {
    [CmdletBinding()]
    param(
        [ValidateSet('Don', 'McConnell')][string]$Shop,
        [ValidateSet('Beef', 'Hog')][string]$Species,
        [ValidateSet('Whole', 'Half')][string]$Portion,
        [datetime]$From = (Get-Date).Date,
        [datetime]$Through = [datetime]::MaxValue,
        [switch]$IncludeFull
    )
    $filter = "s.SlotDate >= '$($From.ToString('yyyy-MM-dd'))' AND s.SlotDate <= '$($Through.ToString('yyyy-MM-dd'))'"
    if ($Shop) { $filter += " AND s.Shop = '$Shop'" }
    if ($Species) { $filter += " AND s.Species = '$Species'" }
    $units = if ($Portion) { Get-BSPortionUnits $Portion } else { 2 }
    $having = if ($IncludeFull) { '' } else { "WHERE AvailableUnits >= $units" }
    Invoke-BSSchedulingQuery -Query @"
SELECT * FROM (
 SELECT s.SlotDate,s.Shop,s.Species,s.TotalSlots,
 COUNT(o.OrderId) AS BookingCount,
 COALESCE(SUM(CASE o.Portion WHEN 'Whole' THEN 4 WHEN 'Half' THEN 2 ELSE 0 END),0) AS ReservedUnits,
 s.TotalSlots*4-COALESCE(SUM(CASE o.Portion WHEN 'Whole' THEN 4 WHEN 'Half' THEN 2 ELSE 0 END),0) AS AvailableUnits,
 (s.TotalSlots*4-COALESCE(SUM(CASE o.Portion WHEN 'Whole' THEN 4 WHEN 'Half' THEN 2 ELSE 0 END),0))/2 AS AvailableHalves
 FROM DailySlots s LEFT JOIN Orders o ON o.SlotDate=s.SlotDate AND o.SlotShop=s.Shop AND o.Species=s.Species
 WHERE $filter GROUP BY s.SlotDate,s.Shop,s.Species
) $having ORDER BY SlotDate,Shop,Species;
"@
}
