function New-BSCutSheetLink {
    <#
    .SYNOPSIS
    Creates a private, 90-day email link for a McConnell beef order.
    .DESCRIPTION
    Stores only the SHA-256 hash of a random 256-bit token in the explicit ButcherShop database.
    Existing links remain valid for resends. Call from trusted staff or booking code only.
    .PARAMETER OrderId
    The McConnell beef order to authorize.
    .PARAMETER BaseUrl
    Public HTTPS origin of the PSU server, without the ButcherShop app path.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidateRange(1, [int]::MaxValue)][int]$OrderId,
        [ValidateSet('Beef','Hog')][string]$Species = 'Beef',
        [ValidateSet('McConnell','Don')][string]$Shop = 'McConnell',
        [uri]$BaseUrl = 'https://psu.willywonka.dev'
    )
    if (-not $BaseUrl.IsAbsoluteUri -or $BaseUrl.Scheme -ne 'https' -or
        $BaseUrl.AbsolutePath -ne '/' -or $BaseUrl.Query -or $BaseUrl.Fragment -or $BaseUrl.UserInfo) {
        throw 'Cut-sheet BaseUrl must be an HTTPS origin without a path, query, or credentials.'
    }
    Initialize-BSCutSheetStorage
    $token = [Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(32)).ToLowerInvariant()
    $hash = Get-BSCutSheetHash $token
    $created = @(Invoke-BSSchedulingQuery -Query @"
BEGIN IMMEDIATE;
INSERT INTO BSCutSheetLinks(TokenHash,OrderId,ExpiresAt)
SELECT '$hash',OrderId,datetime('now','+90 days') FROM Orders
WHERE OrderId=$OrderId AND Species='$Species' AND SlotShop='$Shop' AND Status <> 'Cancelled';
INSERT INTO BSCutSheetLinkBindings(TokenHash,Shop,Species)
 SELECT l.TokenHash,o.SlotShop,o.Species FROM BSCutSheetLinks l JOIN Orders o ON o.OrderId=l.OrderId WHERE l.TokenHash='$hash';
SELECT changes() AS Created;
COMMIT;
"@)
    if ($created[0].Created -ne 1) { throw "A cut-sheet link requires an active $Shop $($Species.ToLowerInvariant()) order." }
    "$($BaseUrl.GetLeftPart([UriPartial]::Authority))/butchershop-cutsheet/$token"
}
