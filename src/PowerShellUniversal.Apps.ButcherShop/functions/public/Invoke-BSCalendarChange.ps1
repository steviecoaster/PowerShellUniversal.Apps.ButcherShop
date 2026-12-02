function Invoke-BSCalendarChange {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Create', 'Update', 'Delete')]
        [string]$Action,
        [string]$Id,
        [string]$Name,
        [string]$Color
    )

    Import-Module PowerShellUniversal.Component.CalendarKit -ErrorAction Stop
    if ($Action -eq 'Delete') {
        Remove-UDCalendar -Path $script:CalendarDatabasePath -Id $Id -ErrorAction Stop
        return
    }

    if ($Action -eq 'Update') {
        $calendar = Get-UDCalendar -Path $script:CalendarDatabasePath -Id $Id -ErrorAction Stop
        if (-not $calendar) {
            throw 'Calendar not found. Refresh the calendar settings.'
        }
        $calendar.name = $Name
        $calendar.color = $Color
        $null = Save-UDCalendar -Path $script:CalendarDatabasePath -Calendar $calendar -Mode Update -ExpectedAccessJson $calendar._accessJson -ErrorAction Stop
    }
    else {
        $calendar = @{ name = $Name; color = $Color; AllAuthenticatedView = $true; AllAuthenticatedEdit = $true }
        $null = Save-UDCalendar -Path $script:CalendarDatabasePath -Calendar $calendar -Mode Create -ErrorAction Stop
    }
}
