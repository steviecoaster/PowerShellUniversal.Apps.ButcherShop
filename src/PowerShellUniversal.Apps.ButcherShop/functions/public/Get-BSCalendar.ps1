function Get-BSCalendar {
    [CmdletBinding()]
    param()

    Import-Module PowerShellUniversal.Component.CalendarKit -ErrorAction Stop
    foreach ($calendar in Get-UDCalendar -Path $script:CalendarDatabasePath -ErrorAction Stop) {
        @{
            id     = $calendar.id
            label  = $calendar.name
            color  = $calendar.color
            active = $true
        }
    }
}
