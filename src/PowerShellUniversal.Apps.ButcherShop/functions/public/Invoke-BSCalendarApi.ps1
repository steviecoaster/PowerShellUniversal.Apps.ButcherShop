function Invoke-BSCalendarApi {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('GET', 'POST', 'PUT', 'PATCH', 'DELETE')]
        [string]$Method,
        [string]$Body,
        [string]$Id,
        [string]$CalendarId = 'default',
        [Parameter(Mandatory)]
        [AllowNull()]
        [AllowEmptyString()]
        [string]$Identity,
        [string[]]$Roles = @(),
        [switch]$Management
    )

    Import-Module PowerShellUniversal.Component.CalendarKit -ErrorAction Stop
    $parameters = @{
        Path = $script:CalendarDatabasePath
        Method = $Method
        Body = $Body
        Identity = $Identity
        Roles = $Roles
    }
    if ($Id) { $parameters.Id = $Id }
    if ($Management) {
        Invoke-UDCalendarManagementApi @parameters
    }
    else {
        $parameters.CalendarId = $CalendarId
        Invoke-UDCalendarApi @parameters
    }
}
