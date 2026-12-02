param(
    [string]$DatabasePath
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

if (-not $DatabasePath) {
    $DatabasePath = Join-Path (Get-ButcherShopDataPath) 'ButcherShop.db'
}
$script:DatabasePath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($DatabasePath)
$script:TemplatePath = Join-Path $PSScriptRoot 'templates'
Initialize-BSHogCutSheetDefinitions

Export-ModuleMember -Function $Public.BaseName
