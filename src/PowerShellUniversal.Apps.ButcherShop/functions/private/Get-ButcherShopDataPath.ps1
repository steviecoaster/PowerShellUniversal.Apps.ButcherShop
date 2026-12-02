function Get-ButcherShopDataPath {
    if ($IsWindows) {
        if ([string]::IsNullOrWhiteSpace($env:ProgramData)) {
            throw 'ProgramData is not set. Cannot determine the ButcherShop data folder.'
        }
        return Join-Path $env:ProgramData 'ButcherShop'
    }
    if ([string]::IsNullOrWhiteSpace($env:HOME)) {
        throw 'HOME is not set. Cannot determine the ButcherShop data folder.'
    }
    Join-Path $env:HOME 'ButcherShop'
}
