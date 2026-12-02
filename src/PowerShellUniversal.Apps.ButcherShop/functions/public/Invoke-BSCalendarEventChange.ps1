function Invoke-BSCalendarEventChange {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Create', 'Update', 'Delete')]
        [string]$Action,

        [Parameter(Mandatory)]
        $EventData
    )

    $id = [string]$EventData.id
    if ([string]::IsNullOrWhiteSpace($id)) {
        throw 'A calendar event ID is required.'
    }
    if ($id.StartsWith('butchershop-order:', [System.StringComparison]::OrdinalIgnoreCase)) {
        throw 'Booked orders cannot be changed from the calendar. Use the booking workflow instead.'
    }

    Import-Module PowerShellUniversal.Component.CalendarKit -ErrorAction Stop

    $calendarId = if ([string]::IsNullOrWhiteSpace([string]$EventData.calendarId)) { 'default' } else { [string]$EventData.calendarId }
    switch ($Action) {
        'Create' {
            $null = Save-UDCalendarEvent -Path $script:CalendarDatabasePath -CalendarId $calendarId -Mode Create -EventData $EventData -ErrorAction Stop
        }
        'Update' {
            if ([string]::IsNullOrWhiteSpace([string]$EventData.version)) {
                throw 'The event version is missing. Refresh the calendar before editing.'
            }
            $null = Save-UDCalendarEvent -Path $script:CalendarDatabasePath -CalendarId $calendarId -Mode Update -EventData $EventData -ExpectedVersion $EventData.version -ErrorAction Stop
        }
        'Delete' {
            Remove-UDCalendarEvent -Path $script:CalendarDatabasePath -CalendarId $calendarId -Id $id -ErrorAction Stop
        }
    }
}
