function New-BSDonHogCutSheetLink {
    [CmdletBinding()]
    param([Parameter(Mandatory)][ValidateRange(1,[int]::MaxValue)][int]$OrderId, [uri]$BaseUrl='https://psu.willywonka.dev')
    New-BSCutSheetLink -OrderId $OrderId -BaseUrl $BaseUrl -Species Hog -Shop Don
}
