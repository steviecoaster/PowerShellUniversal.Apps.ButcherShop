function Invoke-BSScheduleCalendarApi {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Method,
        [string]$Body,
        [string]$Id,
        [string]$CalendarId = 'default',
        [Parameter(Mandatory)][AllowNull()][AllowEmptyString()][string]$Identity,
        [string[]]$Roles = @(),
        [switch]$Management
    )
    Import-Module PowerShellUniversal.Component.CalendarKit -ErrorAction Stop
    $parameters = @{ Path=$script:CalendarDatabasePath; Method=$Method; Body=$Body; Identity=$Identity; Roles=$Roles }
    if ($Id) { $parameters.Id=$Id }
    if ($Management) {
        if ($Method -eq 'DELETE' -and $Id) {
            $literal = ConvertTo-BSSqlText $Id
            $mapped = @(Invoke-BSSchedulingQuery -Path $script:CalendarDatabasePath -Query "SELECT Shop FROM BSShopCalendars WHERE CalendarId=$literal;")
            if ($mapped.Count) { return New-PSUApiResponse -StatusCode 409 -ContentType 'application/json' -Body '{"error":"This calendar is linked to a shop and cannot be deleted."}' }
        }
        return Invoke-UDCalendarManagementApi @parameters
    }
    if ($Id -like 'butchershop-order:*' -or $Id -like 'bs-availability:*') {
        return New-PSUApiResponse -StatusCode 403 -ContentType 'application/json' -Body '{"error":"Use the booking workflow to change scheduling items."}'
    }
    $parameters.CalendarId=$CalendarId
    $response = Invoke-UDCalendarApi @parameters
    if ($Method -ne 'GET' -or $Id -or $response.StatusCode -ne 200) { return $response }
    try {
        $events = @(ConvertFrom-Json -InputObject $response.Body -ErrorAction Stop)
        $events += @(Get-BSSchedulingCalendarEvents -CalendarId $CalendarId)
        New-PSUApiResponse -StatusCode 200 -ContentType 'application/json' -Body (ConvertTo-Json -InputObject @($events) -Depth 20 -Compress)
    }
    catch {
        Write-Error -Message "Scheduling calendar load failed: $_" -ErrorAction Continue
        New-PSUApiResponse -StatusCode 500 -ContentType 'application/json' -Body '{"error":"Could not load scheduling data. Check the PSU logs and run the scheduling migration."}'
    }
}
