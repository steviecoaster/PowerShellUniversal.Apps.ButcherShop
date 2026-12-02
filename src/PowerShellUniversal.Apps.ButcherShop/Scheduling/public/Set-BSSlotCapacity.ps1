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
