$calendar = New-UDPage -Name 'Scheduling Calendar' -Url '/calendar' -Role @('ButcherShop','Administrator') -Content {
    if (-not (@($Roles) -contains 'ButcherShop' -or @($Roles) -contains 'Administrator')) {
        New-UDTypography -Text 'Staff access is required to view the scheduling calendar.'
        return
    }
    New-UDDynamic -Id 'butcher-calendar-container' -Content {
        Import-Module PowerShellUniversal.Component.CalendarKit -ErrorAction Stop
        New-UDManagedCalendarKit -Id 'butcher-calendar' -DefaultView month -Height 960 -ApiBase '/butchershop-calendarkit'
    }
}
