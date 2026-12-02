function Get-BSSchedulingCalendarEvents {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$CalendarId)
    $id = ConvertTo-BSSqlText $CalendarId
    $mapping = @(Invoke-BSSchedulingQuery -Path $script:CalendarDatabasePath -Query "SELECT Shop FROM BSShopCalendars WHERE CalendarId=$id;")
    if (-not $mapping.Count) { return }
    $shop = $mapping[0].Shop
    foreach ($slot in Get-BSAvailableSlot -Shop $shop) {
        @{
            id = "bs-availability:$shop`:$($slot.Species):$($slot.SlotDate)"
            title = "$($slot.Species) available: $($slot.AvailableHalves) halves"
            start = $slot.SlotDate
            allDay = $true
            editable = $false
            draggable = $false
            resizable = $false
            calendarId = $CalendarId
            description = 'Use Book Slot to take capacity. One whole booking uses two halves.'
        }
    }
    foreach ($booking in Get-BSBookings -Shop $shop) {
        @{
            id = "butchershop-order:$($booking.OrderId)"
            title = "Confirmed #$($booking.OrderId) - $($booking.Species) $($booking.Portion) - $($booking.FirstName) $($booking.LastName)"
            start = $booking.SlotDate
            allDay = $true
            editable = $false
            draggable = $false
            resizable = $false
            calendarId = $CalendarId
            description = 'Staff can cancel or reschedule this booking from Slot Admin.'
        }
    }
}
