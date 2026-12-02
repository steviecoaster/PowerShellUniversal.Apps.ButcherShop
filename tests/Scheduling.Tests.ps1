BeforeAll {
    $root = Join-Path $PSScriptRoot '..\src\PowerShellUniversal.Apps.ButcherShop'
    $modulePath = Join-Path $root 'Scheduling' 'ButcherShop.Scheduling.psd1'
    $migration = Join-Path $PSScriptRoot '..\src\tools\Initialize-SchedulingWorkflow.ps1'
    $calendarRoot = Join-Path $PSScriptRoot '..\..\PowerShellUniversal.Component.CalendarKit\PowerShellUniversal.Component.CalendarKit'
    Get-ChildItem (Join-Path $calendarRoot 'private') -Filter '*.ps1' | ForEach-Object { . $_.FullName }
    foreach ($file in Get-ChildItem (Join-Path $calendarRoot 'private') -Filter '*.ps1') {
        . $file.FullName
    }
    foreach ($name in @('Initialize-UDCalendarSqlite','Get-UDCalendar','Save-UDCalendar','Get-UDCalendarEvent','Save-UDCalendarEvent','Invoke-UDCalendarApi','Invoke-UDCalendarManagementApi','Remove-UDCalendar')) {
        . (Join-Path $calendarRoot "public\$name.ps1")
    }
    function New-PSUApiResponse {
        param([int]$StatusCode,[string]$Body,[string]$ContentType)
        [pscustomobject]@{ StatusCode=$StatusCode; Body=$Body; ContentType=$ContentType }
    }
    function Read-SchedulingDb {
        param([string]$Query)
        Invoke-CalendarSqlite -Path $db -Query $Query
    }
}

Describe 'Whole and half scheduling workflow' {
    BeforeEach {
        $directory = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        $null = New-Item -Path $directory -ItemType Directory
        $db = Join-Path $directory 'ButcherShop.db'
        $calendarDb = Join-Path $directory 'CalendarKit.db'
        $null = Invoke-CalendarSqlite -Path $db -Query (Get-Content (Join-Path $root 'data\Database-Schema.sql') -Raw)
        Initialize-UDCalendarSqlite -Path $calendarDb
        $null = Save-UDCalendar -Path $calendarDb -Calendar @{ id='don'; name="Don's"; color='#112233'; AllAuthenticatedView=$true; AllAuthenticatedEdit=$true }
        $null = Save-UDCalendar -Path $calendarDb -Calendar @{ id='mcconnell'; name='McConnell'; color='#445566'; AllAuthenticatedView=$true; AllAuthenticatedEdit=$true }
        Mock Import-Module {} -ParameterFilter { $Name -eq 'PowerShellUniversal.Component.CalendarKit' }
        & $migration -DatabasePath $db -CalendarDatabasePath $calendarDb -CalendarKitModulePath PowerShellUniversal.Component.CalendarKit
        Import-Module $modulePath -Force -ArgumentList $db,$calendarDb
        & (Get-Module ButcherShop.Scheduling) {
            param($calendarRoot)
            foreach ($file in Get-ChildItem (Join-Path $calendarRoot 'private') -Filter '*.ps1') {
                . $file.FullName
                Set-Item -Path "function:script:$($file.BaseName)" -Value (Get-Item "function:$($file.BaseName)").ScriptBlock
            }
            foreach ($name in @('Initialize-UDCalendarSqlite','Get-UDCalendar','Save-UDCalendar','Get-UDCalendarEvent','Save-UDCalendarEvent','Invoke-UDCalendarApi','Invoke-UDCalendarManagementApi','Remove-UDCalendar')) {
                . (Join-Path $calendarRoot "public\$name.ps1")
                Set-Item -Path "function:script:$name" -Value (Get-Item "function:$name").ScriptBlock
            }
        } $calendarRoot
        Mock Import-Module {} -ModuleName ButcherShop.Scheduling -ParameterFilter { $Name -eq 'PowerShellUniversal.Component.CalendarKit' }
        $day = (Get-Date).Date.AddDays(10)
        Set-BSSlotCapacity -Date $day -Shop Don -Species Beef -WholeAnimals 1
    }
    AfterAll { Remove-Module ButcherShop.Scheduling -ErrorAction SilentlyContinue }

    It 'fits two halves into one whole capacity, prevents overbooking and rolls back customer creation' {
        $first = New-BSBooking -FirstName Jane -LastName Doe -Shop Don -Species Beef -Portion Half -Date $day -RequestId ([guid]::NewGuid())
        (Get-BSAvailableSlot -Shop Don -Species Beef -Portion Half)[0].AvailableHalves | Should -Be 1
        @(Get-BSAvailableSlot -Shop Don -Species Beef -Portion Whole).Count | Should -Be 0
        $second = New-BSBooking -FirstName John -LastName Doe -Shop Don -Species Beef -Portion Half -Date $day -RequestId ([guid]::NewGuid())
        $second.OrderId | Should -Not -Be $first.OrderId
        { New-BSBooking -FirstName Extra -LastName Person -Shop Don -Species Beef -Portion Half -Date $day -RequestId ([guid]::NewGuid()) } | Should -Throw '*capacity*'
        (Read-SchedulingDb 'SELECT COUNT(*) AS Count FROM Customers;').Count | Should -Be 2
        (Read-SchedulingDb 'SELECT ReservedSlots,ReservedPortionUnits FROM DailySlots;').ReservedSlots | Should -Be 2
        @(Get-BSAvailableSlot -Shop Don).Count | Should -Be 0
    }

    It 'confirms a whole booking and makes repeat submissions idempotent' {
        $key = [guid]::NewGuid()
        $one = New-BSBooking -FirstName "O'Neil" -LastName Doe -Shop Don -Species Beef -Portion Whole -Date $day -RequestId $key
        $two = New-BSBooking -FirstName "O'Neil" -LastName Doe -Shop Don -Species Beef -Portion Whole -Date $day -RequestId $key
        $two.OrderId | Should -Be $one.OrderId
        $one.Status | Should -Be Confirmed
        (Read-SchedulingDb 'SELECT COUNT(*) AS Count FROM Orders;').Count | Should -Be 1
        { New-BSBooking -FirstName Jane -LastName Doe -Shop Don -Species Beef -Portion Quarter -Date $day -RequestId ([guid]::NewGuid()) } | Should -Throw
        { New-BSBooking -FirstName Jane -LastName Doe -Shop McConnell -Species Beef -Portion Half -Date $day -RequestId ([guid]::NewGuid()) } | Should -Throw '*capacity*'
    }

    It 'reschedules atomically, keeps the original when the destination is full and releases capacity on cancel' {
        $order = New-BSBooking -FirstName Jane -LastName Doe -Shop Don -Species Beef -Portion Whole -Date $day -RequestId ([guid]::NewGuid())
        { Set-BSBooking -OrderId $order.OrderId -Action Reschedule -Date $day -Shop McConnell } | Should -Throw '*capacity*'
        (Get-BSBookings)[0].SlotShop | Should -Be Don
        Set-BSSlotCapacity -Date $day -Shop McConnell -Species Beef -WholeAnimals 1
        Set-BSBooking -OrderId $order.OrderId -Action Reschedule -Date $day -Shop McConnell
        (Get-BSAvailableSlot -Shop Don)[0].AvailableHalves | Should -Be 2
        @(Get-BSAvailableSlot -Shop McConnell).Count | Should -Be 0
        { Set-BSSlotCapacity -Date $day -Shop McConnell -Species Beef -WholeAnimals 0 } | Should -Throw
        Set-BSBooking -OrderId $order.OrderId -Action Cancel
        (Get-BSAvailableSlot -Shop McConnell)[0].AvailableHalves | Should -Be 2
        @(Get-BSBookings).Count | Should -Be 0
        (Read-SchedulingDb "SELECT Status FROM Orders WHERE OrderId=$($order.OrderId);").Status | Should -Be Cancelled
    }

    It 'displays availability and confirmations only on the mapped shop calendar and protects their edits' {
        $order = New-BSBooking -FirstName Jane -LastName Doe -Shop Don -Species Beef -Portion Half -Date $day -RequestId ([guid]::NewGuid())
        $events = @(Get-BSSchedulingCalendarEvents -CalendarId don)
        $events.Count | Should -Be 2
        @($events | Where-Object editable -ne $false).Count | Should -Be 0
        ($events | Where-Object id -like 'bs-availability:*').title | Should -Match '1 halves'
        @(Get-BSSchedulingCalendarEvents -CalendarId mcconnell).Count | Should -Be 0
        $response = Invoke-BSScheduleCalendarApi -Method GET -CalendarId don -Identity viewer
        $response.StatusCode | Should -Be 200
        @($response.Body | ConvertFrom-Json).Count | Should -Be 2
        (Invoke-BSScheduleCalendarApi -Method DELETE -Id "butchershop-order:$($order.OrderId)" -CalendarId don -Identity viewer).StatusCode | Should -Be 403
        (Invoke-BSScheduleCalendarApi -Management -Method DELETE -Id don -Identity admin -Roles Administrator).StatusCode | Should -Be 409
        $calendar = Get-UDCalendar -Path $calendarDb -Id don
        $calendar.AllAuthenticatedView = $false
        $calendar.AllAuthenticatedEdit = $false
        $null = Save-UDCalendar -Path $calendarDb -Mode Update -Calendar $calendar
        (Invoke-BSScheduleCalendarApi -Method GET -CalendarId don -Identity viewer).StatusCode | Should -Be 403
    }

    It 'reruns migration without losing bookings, counters, or calendar identity' {
        $booking = New-BSBooking -FirstName Jane -LastName Doe -Shop Don -Species Beef -Portion Half -Date $day -RequestId ([guid]::NewGuid())
        & $migration -DatabasePath $db -CalendarDatabasePath $calendarDb -CalendarKitModulePath PowerShellUniversal.Component.CalendarKit
        (Get-BSBookings)[0].OrderId | Should -Be $booking.OrderId
        (Get-BSAvailableSlot -Shop Don)[0].AvailableHalves | Should -Be 1
        (Invoke-CalendarSqlite -Path $calendarDb -Query "SELECT CalendarId FROM BSShopCalendars WHERE Shop='Don';").CalendarId | Should -Be don
        @(Read-SchedulingDb 'PRAGMA foreign_key_check;').Count | Should -Be 0
    }

    It 'allows only two successful half bookings when six users race for one whole capacity' {
        $jobs = @()
        try {
            foreach ($number in 1..6) {
                $jobs += Start-Job -ArgumentList $modulePath,$db,$calendarDb,$day,$number -ScriptBlock {
                    param($modulePath,$db,$calendarDb,$day,$number)
                    Import-Module $modulePath -ArgumentList $db,$calendarDb
                    try {
                        $booking = New-BSBooking -FirstName "Customer$number" -LastName Test -Shop Don -Species Beef -Portion Half -Date $day -RequestId ([guid]::NewGuid()) -ErrorAction Stop
                        [pscustomobject]@{ Confirmed=$true; OrderId=$booking.OrderId }
                    }
                    catch { [pscustomobject]@{ Confirmed=$false; Error=$_.Exception.Message } }
                }
            }
            $null = $jobs | Wait-Job -Timeout 60
            @($jobs | Where-Object State -ne Completed).Count | Should -Be 0
            $results = @($jobs | Receive-Job)
            @($results | Where-Object Confirmed -eq $true).Count | Should -Be 2
            @($results | Where-Object Confirmed -eq $false).Count | Should -Be 4
            @($results | Where-Object { -not $_.Confirmed -and $_.Error -notlike '*capacity*' }).Count | Should -Be 0
            (Read-SchedulingDb 'SELECT COUNT(*) AS Count FROM Customers;').Count | Should -Be 2
            (Get-BSAvailableSlot -Shop Don -IncludeFull)[0].AvailableHalves | Should -Be 0
        }
        finally {
            $jobs | Stop-Job
            $jobs | Remove-Job
        }
    }
}
