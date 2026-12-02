BeforeAll {
    $appRoot = Join-Path $PSScriptRoot '..\src\PowerShellUniversal.Apps.ButcherShop'
    $calendarRoot = $env:CALENDARKIT_MODULE_PATH
    if (-not $calendarRoot) {
        $calendarModule = Get-Module -ListAvailable PowerShellUniversal.Component.CalendarKit | Select-Object -First 1
        if ($calendarModule) {
            $calendarRoot = $calendarModule.ModuleBase
        }
        else {
            $calendarRoot = Join-Path $PSScriptRoot '..\..\PowerShellUniversal.Component.CalendarKit\PowerShellUniversal.Component.CalendarKit'
        }
    }
    if (-not (Test-Path (Join-Path $calendarRoot 'private\Invoke-CalendarSqlite.ps1'))) {
        throw 'CalendarKit source or installed module not found. Set CALENDARKIT_MODULE_PATH to its module directory.'
    }

    Get-ChildItem (Join-Path $calendarRoot 'private') -Filter '*.ps1' | ForEach-Object { . $_.FullName }
    foreach ($name in @('Initialize-UDCalendarSqlite', 'Get-UDCalendar', 'Save-UDCalendar', 'Remove-UDCalendar', 'Get-UDCalendarEvent', 'Save-UDCalendarEvent', 'Remove-UDCalendarEvent')) {
        . (Join-Path $calendarRoot "public\$name.ps1")
    }
    . (Join-Path $appRoot 'functions\public\Get-BSCalendarEvents.ps1')
    . (Join-Path $appRoot 'functions\public\Get-BSCalendar.ps1')
    . (Join-Path $appRoot 'functions\public\Invoke-BSCalendarEventChange.ps1')
    . (Join-Path $appRoot 'functions\public\Invoke-BSCalendarChange.ps1')
    . (Join-Path $appRoot 'functions\public\Invoke-BSCalendarApi.ps1')
    . (Join-Path $calendarRoot 'public\Invoke-UDCalendarApi.ps1')
    . (Join-Path $calendarRoot 'public\Invoke-UDCalendarManagementApi.ps1')

    function New-PSUApiResponse {
        param([int]$StatusCode, [string]$Body, [string]$ContentType)
        [pscustomobject]@{ StatusCode = $StatusCode; Body = $Body; ContentType = $ContentType }
    }
    function New-PSUEndpoint {
        param([string]$Url, [string[]]$Method, [switch]$Authentication, [scriptblock]$Endpoint)
        [pscustomobject]@{ Url = $Url; Method = $Method; Authentication = [bool]$Authentication; Endpoint = $Endpoint }
    }
    function Invoke-BSScheduleCalendarApi {
        param([string]$Method,[string]$Body,[string]$Id,[string]$CalendarId='default',[string]$Identity,[string[]]$Roles,[switch]$Management)
        Invoke-BSCalendarApi -Method $Method -Body $Body -Id $Id -CalendarId $CalendarId -Identity $Identity -Roles $Roles -Management:$Management
    }
    $endpointDefinitions = @(. (Join-Path $appRoot '.universal\endpoints.ps1') | Where-Object Url -like '/butchershop-calendarkit/*')

    function Invoke-UniversalSQLiteQuery {
        [CmdletBinding()]
        param([string]$Path, [string]$Query)
        Invoke-CalendarSqlite -Path $Path -Query $Query
    }
}

Describe 'ButcherShop CalendarKit integration' {
    BeforeEach {
        Mock Import-Module { }
        $directory = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        $null = New-Item -Path $directory -ItemType Directory
        $script:DatabasePath = Join-Path $directory 'ButcherShop.db'
        $script:CalendarDatabasePath = Join-Path $directory 'CalendarKit.db'
        $null = Invoke-CalendarSqlite -Path $script:DatabasePath -Query @"
CREATE TABLE Customers (CustomerId INTEGER PRIMARY KEY, FirstName TEXT, LastName TEXT);
CREATE TABLE Orders (OrderId INTEGER PRIMARY KEY, CustomerId INTEGER, Species TEXT, SlotDate TEXT, SlotShop TEXT);
INSERT INTO Customers VALUES (1, 'Jane', 'Doe');
INSERT INTO Orders VALUES (1, 1, 'Beef', '2025-01-03', 'Don');
INSERT INTO Orders VALUES (2, 1, 'Hog', '2035-09-10', 'Don');
INSERT INTO Orders VALUES (3, 1, 'Hog', '2026-12-01', 'McConnell');
"@
    }

    It 'shows orders for the chosen shop across months as read-only and stores events in the separate database' {
        $event = @{ id = 'event-1'; title = 'Delivery'; start = '2026-12-01'; allDay = $true }
        Invoke-BSCalendarEventChange -Action Create -EventData $event

        $don = @(Get-BSCalendarEvents -Shop Don)
        $don.Count | Should -Be 3
        @($don | Where-Object calendarId -ne 'default').Count | Should -Be 0
        @($don | Where-Object { $_.id -like 'butchershop-order:*' }).Count | Should -Be 2
        ($don | Where-Object id -eq 'butchershop-order:1').editable | Should -BeFalse
        ($don | Where-Object id -eq 'butchershop-order:2').start | Should -Be '2035-09-10'
        ($don | Where-Object id -eq 'event-1').title | Should -Be 'Delivery'
        $mcconnell = @(Get-BSCalendarEvents -Shop McConnell)
        @($mcconnell | Where-Object { $_.id -like 'butchershop-order:*' }).Count | Should -Be 1
        ($mcconnell | Where-Object id -eq 'butchershop-order:3').title | Should -Match 'Jane Doe'
        (Test-Path $script:CalendarDatabasePath) | Should -BeTrue
        @(Invoke-CalendarSqlite -Path $script:DatabasePath -Query "SELECT name FROM sqlite_master WHERE name='calendar_events';").Count | Should -Be 0
    }

    It 'creates and loads the default calendar metadata from the explicit database even when there are no events' {
        $calendar = Get-BSCalendar
        $calendar.id | Should -Be 'default'
        $calendar.label | Should -Be 'Default'
        $calendar.color | Should -Be '#1565c0'
        $calendar.active | Should -BeTrue
        @(Get-UDCalendarEvent -Path $script:CalendarDatabasePath).Count | Should -Be 0
        @(Invoke-CalendarSqlite -Path $script:DatabasePath -Query "SELECT name FROM sqlite_master WHERE name='calendars';").Count | Should -Be 0
    }

    It 'creates, updates and deletes persisted events using optimistic update versions' {
        Invoke-BSCalendarEventChange -Action Create -EventData @{ id = 'event-1'; title = 'Initial'; start = '2026-12-01' }
        $original = Get-UDCalendarEvent -Path $script:CalendarDatabasePath -Id 'event-1'
        $stale = Get-UDCalendarEvent -Path $script:CalendarDatabasePath -Id 'event-1'
        $original.title = 'Updated'
        Invoke-BSCalendarEventChange -Action Update -EventData $original
        (Get-UDCalendarEvent -Path $script:CalendarDatabasePath -Id 'event-1').title | Should -Be 'Updated'
        $stale.title = 'Stale'
        { Invoke-BSCalendarEventChange -Action Update -EventData $stale } | Should -Throw
        (Get-UDCalendarEvent -Path $script:CalendarDatabasePath -Id 'event-1').title | Should -Be 'Updated'
        Invoke-BSCalendarEventChange -Action Delete -EventData @{ id = 'event-1' }
        @(Get-UDCalendarEvent -Path $script:CalendarDatabasePath).Count | Should -Be 0
    }

    It 'rejects order IDs and updates without a version' {
        foreach ($action in @('Create', 'Update', 'Delete')) {
            { Invoke-BSCalendarEventChange -Action $action -EventData @{ id = 'ButcherShop-Order:1' } } | Should -Throw
        }
        { Invoke-BSCalendarEventChange -Action Update -EventData @{ id = 'event-1' } } | Should -Throw '*version*'
        { Get-BSCalendarEvents -Shop "Don' OR 1=1 --" } | Should -Throw
        @(Invoke-CalendarSqlite -Path $script:DatabasePath -Query 'SELECT OrderId FROM Orders;').Count | Should -Be 3
    }

    It 'surfaces duplicate and missing event errors without changing other events' {
        $event = @{ id = 'event-1'; title = 'Delivery'; start = '2026-12-01' }
        Invoke-BSCalendarEventChange -Action Create -EventData $event
        { Invoke-BSCalendarEventChange -Action Create -EventData $event } | Should -Throw
        { Invoke-BSCalendarEventChange -Action Delete -EventData @{ id = 'missing' } } | Should -Throw
        (Get-UDCalendarEvent -Path $script:CalendarDatabasePath -Id 'event-1').title | Should -Be 'Delivery'
    }

    It 'manages additional calendars and their events without changing bookings or calendar grants' {
        Invoke-BSCalendarChange -Action Create -Name 'Deliveries' -Color '#112233'
        $calendar = Get-BSCalendar | Where-Object label -eq 'Deliveries'
        $calendar.id | Should -Not -BeNullOrEmpty
        $raw = Get-UDCalendar -Path $script:CalendarDatabasePath -Id $calendar.id
        $raw.AllAuthenticatedEdit | Should -BeTrue
        $raw.EditRoles = @('Scheduling')
        $null = Save-UDCalendar -Path $script:CalendarDatabasePath -Mode Update -Calendar $raw
        Invoke-BSCalendarChange -Action Update -Id $calendar.id -Name 'Truck deliveries' -Color '#445566'
        (Get-UDCalendar -Path $script:CalendarDatabasePath -Id $calendar.id).EditRoles | Should -Contain 'Scheduling'
        $event = @{ id = 'delivery'; calendarId = $calendar.id; title = 'Delivery'; start = '2026-12-01' }
        Invoke-BSCalendarEventChange -Action Create -EventData $event
        $stored = Get-BSCalendarEvents -Shop Don | Where-Object id -eq 'delivery'
        $stored.calendarId | Should -Be $calendar.id
        @(Get-UDCalendarEvent -Path $script:CalendarDatabasePath -CalendarId default).Count | Should -Be 0
        $stored.title = 'Delivery updated'
        Invoke-BSCalendarEventChange -Action Update -EventData $stored
        (Get-BSCalendarEvents -Shop McConnell | Where-Object id -eq 'delivery').title | Should -Be 'Delivery updated'
        { Invoke-BSCalendarChange -Action Delete -Id $calendar.id } | Should -Throw '*events*'
        Invoke-BSCalendarEventChange -Action Delete -EventData $stored
        Invoke-BSCalendarChange -Action Delete -Id $calendar.id
        @(Get-BSCalendar | Where-Object id -eq $calendar.id).Count | Should -Be 0
        { Invoke-BSCalendarChange -Action Delete -Id default } | Should -Throw
        { Invoke-BSCalendarChange -Action Create -Name '' -Color '#112233' } | Should -Throw
        { Invoke-BSCalendarChange -Action Create -Name 'Invalid' -Color 'red' } | Should -Throw
        @(Invoke-CalendarSqlite -Path $script:DatabasePath -Query 'SELECT OrderId FROM Orders;').Count | Should -Be 3
    }

    It 'uses the explicit calendar database and enforces management permissions through the managed API' {
        $response = Invoke-BSCalendarApi -Management -Method GET -Identity 'viewer'
        $response.StatusCode | Should -Be 200
        ($response.Body | ConvertFrom-Json).calendars[0].name | Should -Be 'Default'
        $body = '{"name":"Managed","color":"#112233","AllAuthenticatedView":true,"AllAuthenticatedEdit":true}'
        (Invoke-BSCalendarApi -Management -Method POST -Body $body -Identity 'viewer').StatusCode | Should -Be 403
        $created = Invoke-BSCalendarApi -Management -Method POST -Body $body -Identity 'admin' -Roles @('Administrator')
        $created.StatusCode | Should -Be 201
        $id = ($created.Body | ConvertFrom-Json).id
        $event = '{"id":"managed-event","title":"Delivery","start":"2026-12-01"}'
        (Invoke-BSCalendarApi -Method POST -CalendarId $id -Body $event -Identity 'viewer').StatusCode | Should -Be 201
        $read = Invoke-BSCalendarApi -Method GET -CalendarId $id -Identity 'viewer'
        ($read.Body | ConvertFrom-Json)[0].id | Should -Be 'managed-event'
        (Invoke-BSCalendarApi -Method DELETE -CalendarId $id -Id 'managed-event' -Identity 'viewer').StatusCode | Should -Be 204
        (Invoke-BSCalendarApi -Management -Method DELETE -Id $id -Identity 'admin' -Roles @('Administrator')).StatusCode | Should -Be 204
        $orders = @(Get-BSCalendarEvents -Shop McConnell -OrdersOnly)
        $orders.Count | Should -Be 1
        $orders[0].editable | Should -BeFalse
        $orders[0].calendarId | Should -BeNullOrEmpty
        @(Invoke-CalendarSqlite -Path $script:DatabasePath -Query "SELECT name FROM sqlite_master WHERE name='calendars';").Count | Should -Be 0
    }

    It 'runs every authenticated endpoint without importing the app in a fresh API runspace' {
        Mock Get-Module { [pscustomobject]@{ModuleBase=$appRoot} } -ParameterFilter { $Name -eq 'PowerShellUniversal.Apps.ButcherShop' }
        $originalProgramData = $env:ProgramData
        try {
            $env:ProgramData = Join-Path $TestDrive 'endpoint-data'
            $Method = 'GET'
            $Body = ''
            $Identity = 'admin'
            $Roles = @('Administrator')
            $calendarId = 'default'
            $Id = 'missing-event'
            $endpointDefinitions.Count | Should -Be 4
            foreach ($endpoint in $endpointDefinitions) {
                $endpoint.Authentication | Should -BeTrue
                $response = & $endpoint.Endpoint
                $expectedStatus = if ($endpoint.Url.EndsWith('/events/:id')) { 404 } else { 200 }
                $response.StatusCode | Should -Be $expectedStatus
                { $response.Body | ConvertFrom-Json -ErrorAction Stop } | Should -Not -Throw
            }
            Test-Path $script:CalendarDatabasePath | Should -BeTrue
            Should -Invoke Import-Module -Times 0 -ParameterFilter { $Name -eq 'PowerShellUniversal.Apps.ButcherShop' }
            Should -Invoke Import-Module -Times 4 -Exactly -ParameterFilter { $Name -eq 'PowerShellUniversal.Component.CalendarKit' }
        }
        finally {
            $env:ProgramData = $originalProgramData
        }
    }
}
