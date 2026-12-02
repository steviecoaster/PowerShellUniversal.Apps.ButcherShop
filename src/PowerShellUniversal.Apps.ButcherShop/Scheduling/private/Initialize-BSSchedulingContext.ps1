function Initialize-BSSchedulingContext {
    param([string]$DatabasePath, [string]$CalendarDatabasePath)

    if (-not $DatabasePath) {
        $DatabasePath = Join-Path (Get-ButcherShopDataPath) 'ButcherShop.db'
    }
    $script:DatabasePath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($DatabasePath)
    if (-not $CalendarDatabasePath) {
        $CalendarDatabasePath = Join-Path (Split-Path -Parent $script:DatabasePath) 'CalendarKit.db'
    }
    $script:CalendarDatabasePath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($CalendarDatabasePath)
}
