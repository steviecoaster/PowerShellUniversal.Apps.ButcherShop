param(
    [string]$DatabasePath,
    [string]$CalendarDatabasePath
)

$sharedPrivate = Join-Path (Split-Path -Parent $PSScriptRoot) 'functions' 'private'
foreach ($name in @('Get-ButcherShopDataPath', 'Invoke-BSSchedulingQuery', 'ConvertTo-BSSqlText')) {
    . (Join-Path $sharedPrivate "$name.ps1")
}

$Private = @(Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'private') -Filter '*.ps1' -File -ErrorAction Stop | Sort-Object Name)
$Public = @(Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'public') -Filter '*.ps1' -File -ErrorAction Stop | Sort-Object Name)
foreach ($file in @($Private + $Public)) {
    . $file.FullName
}

Initialize-BSSchedulingContext -DatabasePath $DatabasePath -CalendarDatabasePath $CalendarDatabasePath

Export-ModuleMember -Function $Public.BaseName
