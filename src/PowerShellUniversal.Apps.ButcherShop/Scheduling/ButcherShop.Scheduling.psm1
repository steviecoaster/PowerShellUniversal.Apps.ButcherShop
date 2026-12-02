param(
    [string]$DatabasePath = (Join-Path $env:ProgramData 'ButcherShop\ButcherShop.db'),
    [string]$CalendarDatabasePath = (Join-Path $env:ProgramData 'ButcherShop\CalendarKit.db')
)

$script:DatabasePath = $DatabasePath
$script:CalendarDatabasePath = $CalendarDatabasePath

. (Join-Path $PSScriptRoot 'SQLite.ps1')

function Get-BSPortionUnits {
    param([Parameter(Mandatory)][ValidateSet('Whole', 'Half')][string]$Portion)
    switch ($Portion) {
        Whole { 4 }
        Half { 2 }
    }
}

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

function Set-BSSlotCapacity {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][datetime]$Date,
        [Parameter(Mandatory)][ValidateSet('Don', 'McConnell')][string]$Shop,
        [Parameter(Mandatory)][ValidateSet('Beef', 'Hog')][string]$Species,
        [Parameter(Mandatory)][ValidateRange(0, 10000)][int]$WholeAnimals
    )
    if ($Date.Date -lt (Get-Date).Date) { throw 'Capacity can only be managed for today or a future date.' }
    $day = $Date.ToString('yyyy-MM-dd')
    $null = Invoke-BSSchedulingQuery -Query @"
BEGIN IMMEDIATE;
INSERT INTO DailySlots(SlotDate,Shop,Species,TotalSlots,ReservedSlots,ReservedPortionUnits)
VALUES('$day','$Shop','$Species',$WholeAnimals,0,0)
ON CONFLICT(SlotDate,Species,Shop) DO UPDATE SET TotalSlots=excluded.TotalSlots;
COMMIT;
"@
}

function New-BSBooking {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$FirstName,
        [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$LastName,
        [string]$Phone,
        [string]$Email,
        [string]$Notes,
        [Parameter(Mandatory)][ValidateSet('Don', 'McConnell')][string]$Shop,
        [Parameter(Mandatory)][ValidateSet('Beef', 'Hog')][string]$Species,
        [Parameter(Mandatory)][ValidateSet('Whole', 'Half')][string]$Portion,
        [Parameter(Mandatory)][datetime]$Date,
        [Parameter(Mandatory)][guid]$RequestId
    )
    if ([string]::IsNullOrWhiteSpace($FirstName) -or [string]::IsNullOrWhiteSpace($LastName)) { throw 'First and last names are required.' }
    if ($Date.Date -lt (Get-Date).Date) { throw 'Please select today or a future booking date.' }
    $day = $Date.ToString('yyyy-MM-dd')
    $first = ConvertTo-BSSqlText $FirstName.Trim()
    $last = ConvertTo-BSSqlText $LastName.Trim()
    $phoneSql = ConvertTo-BSSqlText $Phone
    $emailSql = ConvertTo-BSSqlText $Email
    $notesSql = ConvertTo-BSSqlText $Notes
    $key = $RequestId.ToString()
    $booking = Invoke-BSSchedulingQuery -Query @"
BEGIN IMMEDIATE;
CREATE TEMP TABLE request_state AS SELECT OrderId FROM BSBookingRequests WHERE RequestId='$key';
INSERT INTO Customers(FirstName,LastName,Phone,Email)
SELECT $first,$last,$phoneSql,$emailSql WHERE NOT EXISTS(SELECT 1 FROM request_state);
CREATE TEMP TABLE customer AS SELECT last_insert_rowid() AS CustomerId;
INSERT INTO Orders(CustomerId,Species,Portion,DropOffDate,SlotDate,SlotShop,Status,Notes)
SELECT CustomerId,'$Species','$Portion','$day','$day','$Shop','Confirmed',$notesSql
FROM customer WHERE NOT EXISTS(SELECT 1 FROM request_state);
INSERT INTO BSBookingRequests(RequestId,OrderId)
SELECT '$key',last_insert_rowid() WHERE NOT EXISTS(SELECT 1 FROM request_state);
SELECT o.OrderId,o.SlotDate,o.SlotShop,o.Species,o.Portion,o.Status FROM Orders o
JOIN BSBookingRequests r ON r.OrderId=o.OrderId WHERE r.RequestId='$key';
COMMIT;
"@
    if (-not $booking.SlotDate -or $booking.Status -eq 'Cancelled') {
        throw 'This submission was cancelled. Start a new booking.'
    }
    $booking
}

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

function Set-BSBooking {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidateRange(1, [int]::MaxValue)][int]$OrderId,
        [Parameter(Mandatory)][ValidateSet('Cancel', 'Reschedule')][string]$Action,
        [datetime]$Date,
        [ValidateSet('Don', 'McConnell')][string]$Shop
    )
    if ($Action -eq 'Reschedule') {
        if (-not $Shop -or $Date.Date -lt (Get-Date).Date) { throw 'Select a shop and a current or future date.' }
        $changes = "SlotDate='$($Date.ToString('yyyy-MM-dd'))',DropOffDate='$($Date.ToString('yyyy-MM-dd'))',SlotShop='$Shop',Status='Confirmed'"
    }
    else { $changes = "SlotDate=NULL,SlotShop=NULL,Status='Cancelled'" }
    $null = Invoke-BSSchedulingQuery -Query @"
BEGIN IMMEDIATE;
CREATE TEMP TABLE booking_guard(ok INTEGER CONSTRAINT booking_not_found CHECK(ok=1));
INSERT INTO booking_guard SELECT CASE WHEN EXISTS(SELECT 1 FROM Orders WHERE OrderId=$OrderId AND SlotDate IS NOT NULL) THEN 1 ELSE 0 END;
UPDATE Orders SET $changes,UpdatedAt=CURRENT_TIMESTAMP WHERE OrderId=$OrderId;
COMMIT;
"@
}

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

function Invoke-BSScheduleCalendarApi {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Method,
        [string]$Body,
        [string]$Id,
        [string]$CalendarId = 'default',
        [Parameter(Mandatory)][AllowNull()][AllowEmptyString()][string]$Identity,
        [string[]]$Roles = @(),
        [switch]$Management
    )
    Import-Module PowerShellUniversal.Component.CalendarKit -ErrorAction Stop
    $parameters = @{ Path=$script:CalendarDatabasePath; Method=$Method; Body=$Body; Identity=$Identity; Roles=$Roles }
    if ($Id) { $parameters.Id=$Id }
    if ($Management) {
        if ($Method -eq 'DELETE' -and $Id) {
            $literal = ConvertTo-BSSqlText $Id
            $mapped = @(Invoke-BSSchedulingQuery -Path $script:CalendarDatabasePath -Query "SELECT Shop FROM BSShopCalendars WHERE CalendarId=$literal;")
            if ($mapped.Count) { return New-PSUApiResponse -StatusCode 409 -ContentType 'application/json' -Body '{"error":"This calendar is linked to a shop and cannot be deleted."}' }
        }
        return Invoke-UDCalendarManagementApi @parameters
    }
    if ($Id -like 'butchershop-order:*' -or $Id -like 'bs-availability:*') {
        return New-PSUApiResponse -StatusCode 403 -ContentType 'application/json' -Body '{"error":"Use the booking workflow to change scheduling items."}'
    }
    $parameters.CalendarId=$CalendarId
    $response = Invoke-UDCalendarApi @parameters
    if ($Method -ne 'GET' -or $Id -or $response.StatusCode -ne 200) { return $response }
    try {
        $events = @(ConvertFrom-Json -InputObject $response.Body -ErrorAction Stop)
        $events += @(Get-BSSchedulingCalendarEvents -CalendarId $CalendarId)
        New-PSUApiResponse -StatusCode 200 -ContentType 'application/json' -Body (ConvertTo-Json -InputObject @($events) -Depth 20 -Compress)
    }
    catch {
        Write-Error -Message "Scheduling calendar load failed: $_" -ErrorAction Continue
        New-PSUApiResponse -StatusCode 500 -ContentType 'application/json' -Body '{"error":"Could not load scheduling data. Check the PSU logs and run the scheduling migration."}'
    }
}

Export-ModuleMember -Function Get-BSPortionUnits,Get-BSAvailableSlot,Set-BSSlotCapacity,New-BSBooking,Get-BSBookings,Set-BSBooking,Get-BSSchedulingCalendarEvents,Invoke-BSScheduleCalendarApi
