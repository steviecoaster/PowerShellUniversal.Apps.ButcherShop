function Invoke-BSBeefCutSheetApi {
    [CmdletBinding()]
    param([string]$Token, [ValidateSet('GET','POST')][string]$Method, [string]$Body)
    Invoke-BSCutSheetApi @PSBoundParameters
}
