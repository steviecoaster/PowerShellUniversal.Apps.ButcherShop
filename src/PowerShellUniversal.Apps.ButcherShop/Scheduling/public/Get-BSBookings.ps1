function Get-BSBookings {
    [CmdletBinding()]
    param([ValidateSet('Don', 'McConnell')][string]$Shop)
    $filter = if ($Shop) { " AND o.SlotShop='$Shop'" } else { '' }
    Invoke-BSSchedulingQuery -Query @"
SELECT o.OrderId,o.SlotDate,o.SlotShop,o.Species,o.Portion,o.Status,c.FirstName,c.LastName
FROM Orders o JOIN Customers c ON c.CustomerId=o.CustomerId
WHERE o.SlotDate IS NOT NULL $filter ORDER BY o.SlotDate,o.OrderId;
"@
}
