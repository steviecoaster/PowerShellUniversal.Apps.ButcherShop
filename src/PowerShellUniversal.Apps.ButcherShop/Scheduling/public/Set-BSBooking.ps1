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
