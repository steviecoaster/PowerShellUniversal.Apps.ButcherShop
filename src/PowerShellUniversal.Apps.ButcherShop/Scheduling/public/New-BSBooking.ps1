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
