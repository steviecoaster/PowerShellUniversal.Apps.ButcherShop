[CmdletBinding()]
param(
    [string]$DatabasePath,
    [string]$CalendarDatabasePath,
    [string]$CalendarKitModulePath
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..' 'PowerShellUniversal.Apps.ButcherShop' 'functions' 'private' 'Get-ButcherShopDataPath.ps1')
if (-not $DatabasePath) {
    $DatabasePath = Join-Path (Get-ButcherShopDataPath) 'ButcherShop.db'
}
$DatabasePath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($DatabasePath)
if (-not $CalendarDatabasePath) {
    $CalendarDatabasePath = Join-Path (Split-Path -Parent $DatabasePath) 'CalendarKit.db'
}
$CalendarDatabasePath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($CalendarDatabasePath)
if (-not $CalendarKitModulePath) {
    if (Get-Module -ListAvailable PowerShellUniversal.Component.CalendarKit) {
        $CalendarKitModulePath = 'PowerShellUniversal.Component.CalendarKit'
    }
    elseif ($IsWindows) {
        $CalendarKitModulePath = Join-Path $env:ProgramData 'UniversalAutomation\Repository\Modules\PowerShellUniversal.Component.CalendarKit\PowerShellUniversal.Component.CalendarKit.psd1'
        if (-not (Test-Path -LiteralPath $CalendarKitModulePath -PathType Leaf)) {
            throw "CalendarKit is not on PSModulePath or in the default PSU repository. Pass -CalendarKitModulePath with the installed module's manifest path."
        }
    }
    else {
        throw 'CalendarKit is not on PSModulePath. Pass -CalendarKitModulePath with the installed module manifest path.'
    }
}
Import-Module $CalendarKitModulePath -ErrorAction Stop
$sqlite = (Get-Command sqlite3 -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
function Invoke-Sql {
    param([string]$Path, [string]$Query)
    $output = @(".timeout 5000`n$Query" | & $sqlite -batch -bail -json $Path 2>&1)
    if ($LASTEXITCODE -ne 0) { throw "Scheduling migration failed: $($output -join "`n")" }
    if ($output.Count) { ConvertFrom-Json -InputObject ($output -join "`n") -ErrorAction Stop }
}
if (-not (Test-Path -LiteralPath $DatabasePath -PathType Leaf)) { throw "ButcherShop database not found: $DatabasePath" }
$backup = "$DatabasePath.scheduling.$([guid]::NewGuid().ToString('N')).bak"
$null = Invoke-Sql -Path $DatabasePath -Query (".backup '{0}'" -f $backup.Replace("'", "''"))
Write-Host "Backup: $backup"

$changes = @()
foreach ($table in @('Orders', 'DailySlots')) {
    $definition = Invoke-Sql -Path $DatabasePath -Query "SELECT sql FROM sqlite_master WHERE type='table' AND name='$table';"
    if (-not $definition) { throw "Required table missing: $table" }
    $columns = @(Invoke-Sql -Path $DatabasePath -Query "PRAGMA table_info('$table');")
    $required = if ($table -eq 'Orders') { @('SlotShop', 'Notes') } else { @('ReservedPortionUnits') }
    foreach ($column in $required) {
        if ($column -notin $columns.name) {
            $type = if ($column -eq 'ReservedPortionUnits') { 'INTEGER NOT NULL DEFAULT 0' } else { 'TEXT' }
            $null = Invoke-Sql -Path $DatabasePath -Query "ALTER TABLE $table ADD COLUMN $column $type;"
        }
    }
    $definition = Invoke-Sql -Path $DatabasePath -Query "SELECT sql FROM sqlite_master WHERE type='table' AND name='$table';"
    $sql = $definition.sql
    if ($table -eq 'DailySlots') {
        $sql = $sql -replace ',\s*CHECK\s*\(\s*ReservedSlots\s*<=\s*TotalSlots\s*\)', ''
    }
    if ($sql -ne $definition.sql) {
        $newName = "BSMigration_$table"
        $sql = $sql -replace "(?i)^CREATE TABLE\s+[`"'\[]?$table[`"'\]]?", "CREATE TABLE $newName"
        if ($sql -notmatch "^CREATE TABLE $newName\b") { throw "Cannot rebuild unsupported table definition: $table" }
        $columns = @(Invoke-Sql -Path $DatabasePath -Query "PRAGMA table_info('$table');")
        $names = ($columns | ForEach-Object { '"' + $_.name.Replace('"', '""') + '"' }) -join ','
        $objects = @(Invoke-Sql -Path $DatabasePath -Query "SELECT sql FROM sqlite_master WHERE tbl_name='$table' AND type IN ('index','trigger') AND sql IS NOT NULL;")
        $changes += "$sql; INSERT INTO $newName($names) SELECT $names FROM $table; DROP TABLE $table; ALTER TABLE $newName RENAME TO $table;"
        $changes += @($objects | ForEach-Object { "$($_.sql);" })
    }
}

$guards = @'
CREATE TABLE IF NOT EXISTS BSBookingRequests(
 RequestId TEXT PRIMARY KEY, OrderId INTEGER NOT NULL UNIQUE REFERENCES Orders(OrderId) ON DELETE CASCADE
);
DROP TRIGGER IF EXISTS bs_booking_capacity_insert;
DROP TRIGGER IF EXISTS bs_booking_capacity_update;
DROP TRIGGER IF EXISTS bs_capacity_update;
DROP TRIGGER IF EXISTS bs_booking_counts_insert;
DROP TRIGGER IF EXISTS bs_booking_counts_update;
DROP TRIGGER IF EXISTS bs_booking_counts_delete;
CREATE TRIGGER bs_booking_capacity_insert BEFORE INSERT ON Orders WHEN NEW.SlotDate IS NOT NULL BEGIN
 SELECT CASE WHEN NOT EXISTS (
  SELECT 1 FROM DailySlots s WHERE s.SlotDate=NEW.SlotDate AND s.Shop=NEW.SlotShop AND s.Species=NEW.Species
  AND s.TotalSlots*4 >= (CASE NEW.Portion WHEN 'Whole' THEN 4 WHEN 'Half' THEN 2 ELSE 999999 END)
   + COALESCE((SELECT SUM(CASE Portion WHEN 'Whole' THEN 4 WHEN 'Half' THEN 2 ELSE 999999 END)
     FROM Orders WHERE SlotDate=NEW.SlotDate AND SlotShop=NEW.SlotShop AND Species=NEW.Species),0)
 ) THEN RAISE(ABORT,'Slot no longer has enough capacity. Choose another date.') END;
END;
CREATE TRIGGER bs_booking_capacity_update BEFORE UPDATE OF SlotDate,SlotShop,Species,Portion ON Orders WHEN NEW.SlotDate IS NOT NULL BEGIN
 SELECT CASE WHEN NOT EXISTS (
  SELECT 1 FROM DailySlots s WHERE s.SlotDate=NEW.SlotDate AND s.Shop=NEW.SlotShop AND s.Species=NEW.Species
  AND s.TotalSlots*4 >= (CASE NEW.Portion WHEN 'Whole' THEN 4 WHEN 'Half' THEN 2 ELSE 999999 END)
   + COALESCE((SELECT SUM(CASE Portion WHEN 'Whole' THEN 4 WHEN 'Half' THEN 2 ELSE 999999 END)
     FROM Orders WHERE OrderId<>OLD.OrderId AND SlotDate=NEW.SlotDate AND SlotShop=NEW.SlotShop AND Species=NEW.Species),0)
 ) THEN RAISE(ABORT,'Slot no longer has enough capacity. Choose another date.') END;
END;
CREATE TRIGGER bs_capacity_update BEFORE UPDATE OF TotalSlots ON DailySlots BEGIN
 SELECT CASE WHEN NEW.TotalSlots*4 < COALESCE((SELECT SUM(CASE Portion WHEN 'Whole' THEN 4 WHEN 'Half' THEN 2 ELSE 999999 END)
 FROM Orders WHERE SlotDate=NEW.SlotDate AND SlotShop=NEW.Shop AND Species=NEW.Species),0)
 THEN RAISE(ABORT,'Capacity cannot be reduced below confirmed bookings.') END;
END;
'@
$counts = @'
UPDATE DailySlots SET
 ReservedSlots=(SELECT COUNT(*) FROM Orders WHERE SlotDate=DailySlots.SlotDate AND SlotShop=DailySlots.Shop AND Species=DailySlots.Species),
 ReservedPortionUnits=COALESCE((SELECT SUM(CASE Portion WHEN 'Whole' THEN 4 WHEN 'Half' THEN 2 ELSE 999999 END)
 FROM Orders WHERE SlotDate=DailySlots.SlotDate AND SlotShop=DailySlots.Shop AND Species=DailySlots.Species),0);
'@
$triggers = @(
    "CREATE TRIGGER bs_booking_counts_insert AFTER INSERT ON Orders BEGIN $counts END;"
    "CREATE TRIGGER bs_booking_counts_update AFTER UPDATE OF SlotDate,SlotShop,Species,Portion ON Orders BEGIN $counts END;"
    "CREATE TRIGGER bs_booking_counts_delete AFTER DELETE ON Orders BEGIN $counts END;"
)
$null = Invoke-Sql -Path $DatabasePath -Query @"
PRAGMA foreign_keys=OFF;
PRAGMA legacy_alter_table=ON;
BEGIN IMMEDIATE;
$($changes -join "`n")
$guards
$($triggers -join "`n")
UPDATE Orders SET Status='Confirmed' WHERE SlotDate IS NOT NULL AND Status='Received';
$counts
CREATE TEMP TABLE integrity_guard(ok INTEGER CONSTRAINT invalid_foreign_keys CHECK(ok=1));
INSERT INTO integrity_guard SELECT CASE WHEN EXISTS(SELECT 1 FROM pragma_foreign_key_check) THEN 0 ELSE 1 END;
COMMIT;
PRAGMA foreign_keys=ON;
PRAGMA legacy_alter_table=OFF;
"@

Initialize-UDCalendarSqlite -Path $CalendarDatabasePath
$calendarBackup = "$CalendarDatabasePath.scheduling.$([guid]::NewGuid().ToString('N')).bak"
$null = Invoke-Sql -Path $CalendarDatabasePath -Query (".backup '{0}'" -f $calendarBackup.Replace("'", "''"))
Write-Host "Calendar backup: $calendarBackup"
$calendars = @(Get-UDCalendar -Path $CalendarDatabasePath)
$mapping = @()
foreach ($shop in @('Don', 'McConnell')) {
    $name = if ($shop -eq 'Don') { "Don's" } else { 'McConnell' }
    $match = @($calendars | Where-Object name -eq $name)
    if ($match.Count -ne 1) { throw "Exactly one calendar named $name is required. Scheduling database migrated; create that calendar and rerun to complete mapping." }
    $mapping += "INSERT INTO BSShopCalendars(Shop,CalendarId) VALUES('$shop','$($match[0].id)') ON CONFLICT(Shop) DO NOTHING;"
}
$null = Invoke-Sql -Path $CalendarDatabasePath -Query @"
BEGIN IMMEDIATE;
CREATE TABLE IF NOT EXISTS BSShopCalendars(Shop TEXT PRIMARY KEY CHECK(Shop IN ('Don','McConnell')),CalendarId TEXT NOT NULL UNIQUE REFERENCES calendars(id));
CREATE TRIGGER IF NOT EXISTS bs_shop_calendar_delete BEFORE DELETE ON calendars
WHEN EXISTS(SELECT 1 FROM BSShopCalendars WHERE CalendarId=OLD.id)
BEGIN SELECT RAISE(ABORT,'This calendar is linked to a shop and cannot be deleted.'); END;
CREATE TRIGGER IF NOT EXISTS bs_reserved_event_ids BEFORE INSERT ON calendar_events
WHEN NEW.id LIKE 'butchershop-order:%' OR NEW.id LIKE 'bs-availability:%'
BEGIN SELECT RAISE(ABORT,'Scheduling event IDs are reserved for bookings and availability.'); END;
$($mapping -join "`n")
COMMIT;
"@
Write-Host 'Scheduling workflow initialized. Existing booked orders are confirmed; shop mappings are stored by calendar ID.'
