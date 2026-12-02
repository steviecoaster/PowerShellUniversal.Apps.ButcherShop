function New-BSBeefCutSheetLink {
    <#
    .SYNOPSIS
    Creates a private 90-day email link for a McConnell beef order.
    .PARAMETER OrderId
    The active McConnell beef order.
    .PARAMETER BaseUrl
    Public HTTPS origin of PSU.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)][ValidateRange(1,[int]::MaxValue)][int]$OrderId,
        [uri]$BaseUrl = 'https://psu.willywonka.dev')
    New-BSCutSheetLink -OrderId $OrderId -BaseUrl $BaseUrl -Species Beef
}
