function Get-BSDonCutSheetOrder {
    param([ValidateRange(1,[int]::MaxValue)][int]$OrderId, [string]$Token)
    $authorization = if ($PSBoundParameters.ContainsKey('Token')) {
        if ($Token -cnotmatch '^[a-f0-9]{64}$') { return }
        $hash = Get-BSCutSheetHash $Token
        $binding = Get-BSCutSheetLinkCondition
        "EXISTS (SELECT 1 FROM BSCutSheetLinks l WHERE l.OrderId=o.OrderId AND l.TokenHash='$hash' AND l.ExpiresAt>datetime('now') AND $binding) AND o.Status<>'Cancelled'"
    } else { "o.OrderId=$OrderId AND o.Status='Confirmed'" }
    $order = Invoke-BSSchedulingQuery -Query "SELECT o.OrderId,o.Species,o.Portion,o.SlotDate,c.FirstName,c.LastName,c.Phone AS CustomerPhone FROM Orders o JOIN Customers c ON c.CustomerId=o.CustomerId WHERE $authorization AND o.SlotShop='Don' AND o.Species IN ('Beef','Hog');"
    if (-not $order) { return }
    $table = if ($order.Species -eq 'Beef') { 'DonBeefCutSheets' } else { 'DonPorkCutSheets' }
    $sheet = Invoke-BSSchedulingQuery -Query "SELECT * FROM $table WHERE OrderId=$($order.OrderId);"
    $values = [ordered]@{}
    if ($sheet) {
        foreach ($property in $sheet.PSObject.Properties) { $values[$property.Name] = $property.Value }
    }
    $values.OrderId = $order.OrderId
    $values.SavedOrderId = if ($sheet) { $order.OrderId } else { $null }
    $values.Species = $order.Species
    $values.SlotDate = $order.SlotDate
    $values.BeefPortion = $order.Portion
    $values.HogPortion = $order.Portion
    $values.FirstName = $order.FirstName
    $values.LastName = $order.LastName
    $values.CustomerPhone = $order.CustomerPhone
    if ($order.Species -eq 'Beef') {
        $detailsTable = Invoke-BSSchedulingQuery -Query "SELECT name FROM sqlite_master WHERE type='table' AND name='BSDonBeefDetails';"
        if ($detailsTable) {
            $detail = Invoke-BSSchedulingQuery -Query "SELECT ArmEnglishRoastBoneChoice FROM BSDonBeefDetails WHERE OrderId=$($order.OrderId);"
            $values.ArmEnglishRoastBoneChoice = $detail.ArmEnglishRoastBoneChoice
        }
    }
    [pscustomobject]$values
}
