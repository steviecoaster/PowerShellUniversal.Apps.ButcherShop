New-PSUEndpoint -Url '/butchershop-calendarkit/calendars' -Method @('GET', 'POST') -Authentication -Endpoint {
    $module = Get-Module -ListAvailable PowerShellUniversal.Apps.ButcherShop | Select-Object -First 1
    if (-not $module) { throw 'ButcherShop module not found.' }
    Import-Module (Join-Path $module.ModuleBase 'Scheduling' 'ButcherShop.Scheduling.psd1') -ErrorAction Stop
    Invoke-BSScheduleCalendarApi -Management -Method $Method -Body $Body -Identity $Identity -Roles @($Roles)
}

New-PSUEndpoint -Url '/butchershop-calendarkit/calendars/:calendarId' -Method @('GET', 'PUT', 'DELETE') -Authentication -Endpoint {
    $module = Get-Module -ListAvailable PowerShellUniversal.Apps.ButcherShop | Select-Object -First 1
    if (-not $module) { throw 'ButcherShop module not found.' }
    Import-Module (Join-Path $module.ModuleBase 'Scheduling' 'ButcherShop.Scheduling.psd1') -ErrorAction Stop
    Invoke-BSScheduleCalendarApi -Management -Method $Method -Body $Body -Id $calendarId -Identity $Identity -Roles @($Roles)
}

New-PSUEndpoint -Url '/butchershop-calendarkit/calendars/:calendarId/events' -Method @('GET', 'POST') -Authentication -Endpoint {
    $module = Get-Module -ListAvailable PowerShellUniversal.Apps.ButcherShop | Select-Object -First 1
    if (-not $module) { throw 'ButcherShop module not found.' }
    Import-Module (Join-Path $module.ModuleBase 'Scheduling' 'ButcherShop.Scheduling.psd1') -ErrorAction Stop
    Invoke-BSScheduleCalendarApi -Method $Method -Body $Body -CalendarId $calendarId -Identity $Identity -Roles @($Roles)
}

New-PSUEndpoint -Url '/butchershop-calendarkit/calendars/:calendarId/events/:id' -Method @('GET', 'PUT', 'PATCH', 'DELETE') -Authentication -Endpoint {
    $module = Get-Module -ListAvailable PowerShellUniversal.Apps.ButcherShop | Select-Object -First 1
    if (-not $module) { throw 'ButcherShop module not found.' }
    Import-Module (Join-Path $module.ModuleBase 'Scheduling' 'ButcherShop.Scheduling.psd1') -ErrorAction Stop
    Invoke-BSScheduleCalendarApi -Method $Method -Body $Body -Id $Id -CalendarId $calendarId -Identity $Identity -Roles @($Roles)
}

New-PSUEndpoint -Url '/butchershop-cutsheet/:token' -Method @('GET', 'POST') -Endpoint {
    $module = Get-Module -ListAvailable PowerShellUniversal.Apps.ButcherShop | Select-Object -First 1
    if (-not $module) { throw 'ButcherShop module not found.' }
    Import-Module (Join-Path $module.ModuleBase 'cutsheets' 'ButcherShop.CutSheets.psd1') -ErrorAction Stop
    Invoke-BSCutSheetApi -Token $token -Method $Method -Body $Body
}

New-PSUEndpoint -Url '/butchershop-cutorder/:orderId/print' -Method 'GET' -Authentication -Endpoint {
    $module = Get-Module -ListAvailable PowerShellUniversal.Apps.ButcherShop | Select-Object -First 1
    if (-not $module) { throw 'ButcherShop module not found.' }
    Import-Module (Join-Path $module.ModuleBase 'cutsheets' 'ButcherShop.CutSheets.psd1') -ErrorAction Stop
    Invoke-BSCutSheetPrintApi -OrderId $orderId -Roles @($Roles)
}
