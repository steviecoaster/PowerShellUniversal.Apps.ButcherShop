function Show-DonBeefCutOrder {
    <#
    .SYNOPSIS
    Opens the private Don beef cutting sheet for trusted staff.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)][int]$OrderId)
    if (-not (@($Roles) -contains 'Administrator' -or @($Roles) -contains 'ButcherShop')) {
        New-UDTypography -Text 'Please use the private cut-sheet link in your confirmation email. Contact the shop if you need a replacement.'
        return
    }
    try {
        $url = New-BSDonBeefCutSheetLink -OrderId $OrderId -BaseUrl (Get-BSEmailSettings).PublicUrl -ErrorAction Stop
        Invoke-UDRedirect -Url $url
    }
    catch {
        Write-Error -Message "Unable to open Don beef cut sheet: $($_.Exception.Message)" -ErrorAction Continue
        Show-UDToast -Message 'Unable to open this cut sheet. Check the order and application logs.' -BackgroundColor '#fef3f2' -MessageColor '#b42318'
    }
}
