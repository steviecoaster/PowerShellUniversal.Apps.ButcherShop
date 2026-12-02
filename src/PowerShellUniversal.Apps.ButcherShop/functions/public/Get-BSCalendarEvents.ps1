function Get-BSCalendarEvents {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Don', 'McConnell')]
        [string]$Shop,
        [switch]$OrdersOnly
    )

    Import-Module PowerShellUniversal.Component.CalendarKit -ErrorAction Stop

    $query = @"
SELECT o.OrderId, o.Species, o.SlotDate, c.FirstName, c.LastName
FROM Orders o
JOIN Customers c ON c.CustomerId = o.CustomerId
WHERE o.SlotDate IS NOT NULL AND o.SlotShop = '$Shop'
ORDER BY o.SlotDate, o.OrderId;
"@
    $orders = @(Invoke-UniversalSQLiteQuery -Path $script:DatabasePath -Query $query -ErrorAction Stop)
    foreach ($order in $orders) {
        @{
            id       = "butchershop-order:$($order.OrderId)"
            title    = "Order #$($order.OrderId) - $($order.Species) - $($order.FirstName) $($order.LastName)"
            start    = ([datetime]$order.SlotDate).ToString('yyyy-MM-dd')
            allDay   = $true
            editable = $false
            calendarId = if ($OrdersOnly) { $null } else { 'default' }
        }
    }

    if ($OrdersOnly) { return }
    foreach ($calendar in Get-BSCalendar -ErrorAction Stop) {
        Get-UDCalendarEvent -Path $script:CalendarDatabasePath -CalendarId $calendar.id -ErrorAction Stop | ForEach-Object {
            $_ | Add-Member -NotePropertyName calendarId -NotePropertyValue $calendar.id -Force -PassThru
        }
    }
}
