param(
    [string]$DatabasePath = (Join-Path $env:ProgramData 'ButcherShop\ButcherShop.db')
)

$script:DatabasePath = $DatabasePath
. (Join-Path $PSScriptRoot '..\Scheduling\SQLite.ps1')

function Initialize-BSCutSheetStorage {
    if (-not (Test-Path -LiteralPath $script:DatabasePath -PathType Leaf)) {
        throw 'ButcherShop database must exist before creating a cut-sheet link.'
    }
    $null = Invoke-BSSchedulingQuery -Query @'
CREATE TABLE IF NOT EXISTS BSCutSheetLinks (
 TokenHash TEXT PRIMARY KEY,
 OrderId INTEGER NOT NULL REFERENCES Orders(OrderId) ON DELETE CASCADE,
 ExpiresAt TEXT NOT NULL,
 CreatedAt TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX IF NOT EXISTS IX_BSCutSheetLinks_Order ON BSCutSheetLinks(OrderId);
CREATE TABLE IF NOT EXISTS BSMcConnellBeefDetails (
 OrderId INTEGER PRIMARY KEY REFERENCES Orders(OrderId) ON DELETE CASCADE,
 FairNumber TEXT,
 Address TEXT,
 UpdatedAt TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE IF NOT EXISTS McConnellBeefCutSheets (
 OrderId INTEGER PRIMARY KEY REFERENCES Orders(OrderId) ON DELETE CASCADE,
 CustomerName TEXT, Phone TEXT, CallWhenReady INTEGER NOT NULL DEFAULT 0,
 BeefPortion TEXT NOT NULL CHECK (BeefPortion IN ('Whole','Half')),
 HangingWeight REAL, SteaksPerPackage INTEGER, SteakThickness TEXT,
 ArmRoastSizeLbs REAL, ChuckRoastSizeLbs REAL, RumpRoastSizeLbs REAL, TipRoastSizeLbs REAL,
 RoundSteaksPerPackage INTEGER, RoundSteakTenderized INTEGER DEFAULT 0, RoundSteakPlain INTEGER DEFAULT 0,
 ShortRibs INTEGER DEFAULT 0, StewMeat INTEGER DEFAULT 0,
 BulkGroundPkgSizeLbs REAL, Patties INTEGER DEFAULT 0, PattySize TEXT CHECK (PattySize IN ('1/4','1/2')),
 Liver INTEGER DEFAULT 0, Heart INTEGER DEFAULT 0, Tongue INTEGER DEFAULT 0, SoupBones INTEGER DEFAULT 0,
 SpecialInstructions TEXT, CreatedAt TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
'@
    Initialize-BSHogCutSheetStorage
    Initialize-BSDonCutSheetStorage
    # Links issued before shop binding existed were exclusively McConnell links.
    $null = Invoke-BSSchedulingQuery -Query @'
BEGIN IMMEDIATE;
CREATE TABLE IF NOT EXISTS BSCutSheetLinkBindings (
 TokenHash TEXT PRIMARY KEY REFERENCES BSCutSheetLinks(TokenHash) ON DELETE CASCADE,
 Shop TEXT NOT NULL,
 Species TEXT NOT NULL
);
INSERT INTO BSCutSheetLinkBindings(TokenHash,Shop,Species)
 SELECT l.TokenHash,'McConnell',o.Species FROM BSCutSheetLinks l JOIN Orders o ON o.OrderId=l.OrderId WHERE 1
 ON CONFLICT(TokenHash) DO NOTHING;
COMMIT;
'@
}

function Get-BSCutSheetHash {
    param([string]$Value)
    [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($Value))).ToLowerInvariant()
}

function Get-BSCutSheetLinkCondition {
    $table = Invoke-BSSchedulingQuery -Query "SELECT name FROM sqlite_master WHERE type='table' AND name='BSCutSheetLinkBindings';"
    if ($table) { return 'EXISTS (SELECT 1 FROM BSCutSheetLinkBindings b WHERE b.TokenHash=l.TokenHash AND b.Shop=o.SlotShop AND b.Species=o.Species)' }
    # Preserve old McConnell links until trusted link generation upgrades their bindings.
    "o.SlotShop='McConnell'"
}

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

function New-BSHogCutSheetLink {
    <#
    .SYNOPSIS
    Creates a private 90-day email link for a McConnell hog order.
    .PARAMETER OrderId
    The active McConnell hog order.
    .PARAMETER BaseUrl
    Public HTTPS origin of PSU.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)][ValidateRange(1,[int]::MaxValue)][int]$OrderId,
        [uri]$BaseUrl = 'https://psu.willywonka.dev')
    New-BSCutSheetLink -OrderId $OrderId -BaseUrl $BaseUrl -Species Hog
}

function Get-BSCutSheetOrder {
    param([string]$Token, [ValidateRange(1,[int]::MaxValue)][int]$OrderId)
    if ($PSBoundParameters.ContainsKey('OrderId')) {
        $authorization = "o.OrderId=$OrderId AND o.Status='Confirmed'"
    }
    else {
        if ($Token -cnotmatch '^[a-f0-9]{64}$') { return }
        $hash = Get-BSCutSheetHash $Token
        $binding = Get-BSCutSheetLinkCondition
        $authorization = "EXISTS (SELECT 1 FROM BSCutSheetLinks l WHERE l.OrderId=o.OrderId AND l.TokenHash='$hash' AND l.ExpiresAt>datetime('now') AND $binding)"
    }
    Invoke-BSSchedulingQuery -Query @"
SELECT o.OrderId,o.Portion AS BeefPortion,o.SlotDate,c.FirstName,c.LastName,c.Phone AS CustomerPhone,
 s.OrderId AS SavedOrderId,s.CustomerName,s.Phone,s.CallWhenReady,s.HangingWeight,s.SteaksPerPackage,s.SteakThickness,
 s.ArmRoastSizeLbs,s.ChuckRoastSizeLbs,s.RumpRoastSizeLbs,s.TipRoastSizeLbs,
 s.RoundSteaksPerPackage,s.RoundSteakTenderized,s.RoundSteakPlain,s.ShortRibs,s.StewMeat,
 s.BulkGroundPkgSizeLbs,s.Patties,s.PattySize,s.Liver,s.Heart,s.Tongue,s.SoupBones,
 s.SpecialInstructions,d.FairNumber,d.Address
FROM Orders o
JOIN Customers c ON c.CustomerId=o.CustomerId
LEFT JOIN McConnellBeefCutSheets s ON s.OrderId=o.OrderId
LEFT JOIN BSMcConnellBeefDetails d ON d.OrderId=o.OrderId
WHERE $authorization
 AND o.Species='Beef' AND o.SlotShop='McConnell' AND o.Status<>'Cancelled';
"@
}

function ConvertFrom-BSCutSheetForm {
    param([string]$Body)
    if ([Text.Encoding]::UTF8.GetByteCount($Body) -gt 32768) { throw [ArgumentException]::new('The form is too large.') }
    $fields = @{}
    foreach ($pair in $Body.Split('&', [StringSplitOptions]::RemoveEmptyEntries)) {
        $parts = $pair.Split('=', 2)
        $name = [Net.WebUtility]::UrlDecode($parts[0])
        if ($fields.ContainsKey($name)) { throw [ArgumentException]::new('Duplicate form fields are not accepted.') }
        $fields[$name] = if ($parts.Count -gt 1) { [Net.WebUtility]::UrlDecode($parts[1]) } else { '' }
    }
    $fields
}

function ConvertTo-BSBeefCutSheet {
    param([hashtable]$Fields)
    $result = @{}
    foreach ($field in @('CustomerName', 'Phone', 'FairNumber', 'Address', 'SteakThickness', 'SpecialInstructions')) {
        $value = [string]$Fields[$field]
        $limit = switch ($field) { CustomerName { 200 } Phone { 100 } Address { 500 } SpecialInstructions { 4000 } default { 80 } }
        if ($value.Length -gt $limit) { throw [ArgumentException]::new("$field is too long.") }
        $result[$field] = $value.Trim()
    }
    if (-not $result.CustomerName -or -not $result.Phone) { throw [ArgumentException]::new('Name and phone number are required.') }
    foreach ($field in @('SteaksPerPackage', 'RoundSteaksPerPackage', 'ArmRoastSizeLbs', 'ChuckRoastSizeLbs', 'RumpRoastSizeLbs', 'TipRoastSizeLbs', 'BulkGroundPkgSizeLbs', 'HangingWeight')) {
        $value = [string]$Fields[$field]
        if ($field -eq 'HangingWeight' -and -not $value.Trim()) { $result[$field] = $null; continue }
        $number = 0d
        if ($value -notmatch '^\d+(\.\d+)?$' -or
            -not [decimal]::TryParse($value, [Globalization.NumberStyles]::AllowDecimalPoint, [Globalization.CultureInfo]::InvariantCulture, [ref]$number)) {
            throw [ArgumentException]::new("Enter a valid number for $field; use zero for cuts you want ground.")
        }
        $maximum = if ($field -eq 'HangingWeight') { 10000 } else { 100 }
        if ($number -lt 0 -or $number -gt $maximum) { throw [ArgumentException]::new("$field is outside the allowed range.") }
        if ($field -like '*PerPackage' -and $number -ne [Math]::Truncate($number)) { throw [ArgumentException]::new("$field must be a whole number.") }
        if ($field -like '*Lbs' -and $number % 0.25 -ne 0) { throw [ArgumentException]::new("$field must use quarter-pound increments.") }
        $result[$field] = $number
    }
    if ($result.BulkGroundPkgSizeLbs -lt 0.25) { throw [ArgumentException]::new('Ground beef package size must be at least 0.25 lb.') }
    if ($result.SteaksPerPackage -gt 0 -and -not $result.SteakThickness) { throw [ArgumentException]::new('Enter steak thickness, or set steaks per package to zero.') }
    foreach ($field in @('CallWhenReady', 'ShortRibs', 'StewMeat', 'Patties', 'Liver', 'Heart', 'Tongue', 'SoupBones')) {
        if ([string]$Fields[$field] -cnotin @('0', '1')) { throw [ArgumentException]::new("Choose Yes or No for $field.") }
        $result[$field] = [int]$Fields[$field]
    }
    foreach ($field in @('RoundSteakTenderized', 'RoundSteakPlain')) {
        if ($Fields.ContainsKey($field) -and [string]$Fields[$field] -cne '1') { throw [ArgumentException]::new("Invalid $field choice.") }
        $result[$field] = [int]$Fields.ContainsKey($field)
    }
    if ($result.RoundSteaksPerPackage -gt 0 -and -not ($result.RoundSteakTenderized -or $result.RoundSteakPlain)) {
        throw [ArgumentException]::new('Choose tenderized and/or plain for round steaks, or enter zero packages.')
    }
    $result.PattySize = if ($result.Patties) {
        if ([string]$Fields.PattySize -cnotin @('1/4', '1/2')) { throw [ArgumentException]::new('Choose a patty size.') }
        $Fields.PattySize
    } else { $null }
    $result
}

function Save-BSBeefCutSheet {
    param([string]$Token, [hashtable]$Values)
    $hash = Get-BSCutSheetHash $Token
    $binding = Get-BSCutSheetLinkCondition
    $columns = @('CustomerName', 'Phone', 'CallWhenReady', 'HangingWeight', 'SteaksPerPackage', 'SteakThickness',
        'ArmRoastSizeLbs', 'ChuckRoastSizeLbs', 'RumpRoastSizeLbs', 'TipRoastSizeLbs', 'RoundSteaksPerPackage',
        'RoundSteakTenderized', 'RoundSteakPlain', 'ShortRibs', 'StewMeat', 'BulkGroundPkgSizeLbs',
        'Patties', 'PattySize', 'Liver', 'Heart', 'Tongue', 'SoupBones', 'SpecialInstructions')
    $sqlValues = foreach ($column in $columns) {
        if ($null -eq $Values[$column]) { 'NULL' }
        elseif ($Values[$column] -is [string]) { ConvertTo-BSSqlText $Values[$column] }
        else { ([IFormattable]$Values[$column]).ToString($null, [Globalization.CultureInfo]::InvariantCulture) }
    }
    $updates = ($columns | ForEach-Object { "$_=excluded.$_" }) -join ','
    $fair = ConvertTo-BSSqlText $Values.FairNumber
    $address = ConvertTo-BSSqlText $Values.Address
    # Recheck link, shop, status and portion under the write lock, not only during page load.
    $saved = @(Invoke-BSSchedulingQuery -Query @"
BEGIN IMMEDIATE;
CREATE TEMP TABLE AuthorizedCutSheet AS
 SELECT o.OrderId,o.Portion FROM BSCutSheetLinks l JOIN Orders o ON o.OrderId=l.OrderId
 WHERE l.TokenHash='$hash' AND l.ExpiresAt>datetime('now') AND $binding
 AND o.Species='Beef' AND o.SlotShop='McConnell' AND o.Status<>'Cancelled';
INSERT INTO McConnellBeefCutSheets(OrderId,BeefPortion,$($columns -join ','))
 SELECT OrderId,Portion,$($sqlValues -join ',') FROM AuthorizedCutSheet WHERE 1
 ON CONFLICT(OrderId) DO UPDATE SET BeefPortion=excluded.BeefPortion,$updates;
INSERT INTO BSMcConnellBeefDetails(OrderId,FairNumber,Address)
 SELECT OrderId,$fair,$address FROM AuthorizedCutSheet WHERE 1
 ON CONFLICT(OrderId) DO UPDATE SET FairNumber=excluded.FairNumber,Address=excluded.Address,UpdatedAt=CURRENT_TIMESTAMP;
SELECT count(*) AS Saved FROM AuthorizedCutSheet;
COMMIT;
"@)
    if ($saved[0].Saved -ne 1) { throw [UnauthorizedAccessException]::new('This link is expired or the booking is no longer eligible.') }
}

function Get-BSBeefCutSheetHtml {
    param([psobject]$Order, [string]$Token, [hashtable]$Fields, [string]$Notice, [switch]$ErrorNotice)
    $values = @{}
    foreach ($property in $Order.PSObject.Properties) { $values[$property.Name] = $property.Value }
    if (-not $values.CustomerName) { $values.CustomerName = "$($Order.FirstName) $($Order.LastName)" }
    if (-not $values.Phone) { $values.Phone = $Order.CustomerPhone }
    if ($Fields) {
        foreach ($key in $Fields.Keys) { if ($key -notin @('OrderId', 'BeefPortion', 'SlotDate')) { $values[$key] = $Fields[$key] } }
        foreach ($key in @('RoundSteakTenderized', 'RoundSteakPlain')) { $values[$key] = [int]$Fields.ContainsKey($key) }
    }
    $encode = { param($value) [Net.WebUtility]::HtmlEncode([string]$value) }
    $replacements = @{}
    foreach ($key in $values.Keys) {
        $value = $values[$key]
        if ($value -is [IFormattable]) { $value = $value.ToString($null, [Globalization.CultureInfo]::InvariantCulture) }
        $replacements[$key] = & $encode $value
    }
    foreach ($field in @('CallWhenReady', 'ShortRibs', 'StewMeat', 'Patties', 'Liver', 'Heart', 'Tongue', 'SoupBones')) {
        $options = '<option value="">--</option>'
        foreach ($choice in @('0', '1')) {
            $selected = if ($null -ne $values[$field] -and [string]$values[$field] -ceq $choice) { ' selected' } else { '' }
            $label = if ($choice -eq '0') { '0 / No' } else { 'Yes' }
            $options += "<option value=`"$choice`"$selected>$label</option>"
        }
        $replacements["${field}Options"] = $options
    }
    foreach ($field in @('RoundSteakTenderized', 'RoundSteakPlain')) {
        $replacements["${field}Checked"] = if ([string]$values[$field] -ceq '1') { 'checked' } else { '' }
    }
    $replacements.HalfChecked = if ($Order.BeefPortion -eq 'Half') { 'checked' } else { '' }
    $replacements.WholeChecked = if ($Order.BeefPortion -eq 'Whole') { 'checked' } else { '' }
    $weight = "<input class=`"medium`" name=`"HangingWeight`" type=`"number`" min=`"0`" max=`"10000`" step=`"any`" aria-label=`"Hanging weight`" value=`"$($replacements.HangingWeight)`"> wt."
    $replacements.HalfWeight = if ($Order.BeefPortion -eq 'Half') { $weight } else { '____________wt.' }
    $replacements.WholeWeight = if ($Order.BeefPortion -eq 'Whole') { $weight } else { '____________wt.' }
    $replacements.QuarterPattyChecked = if ($values.PattySize -eq '1/4') { 'checked' } else { '' }
    $replacements.HalfPattyChecked = if ($values.PattySize -eq '1/2') { 'checked' } else { '' }
    $replacements.Action = "/butchershop-cutsheet/$Token"
    $replacements.Csrf = Get-BSCutSheetHash "submit:$Token"
    $replacements.Notice = if ($Notice) {
        $class = if ($ErrorNotice) { 'notice error' } else { 'notice' }
        "<div class=`"$class`" role=`"alert`">$(& $encode $Notice)</div>"
    } else { '' }
    $template = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'BeefCutSheet.html') -Raw
    [regex]::Replace($template, '\{\{(\w+)\}\}', [System.Text.RegularExpressions.MatchEvaluator]{
        param($match)
        [string]$replacements[$match.Groups[1].Value]
    })
}

function Invoke-BSCutSheetApi {
    <#
    .SYNOPSIS
    Serves and saves the email-authorized McConnell beef or hog cutting sheet.
    #>
    [CmdletBinding()]
    param([string]$Token, [ValidateSet('GET', 'POST')][string]$Method, [string]$Body)
    $status = 200
    $html = ''
    $headers = @{
        'Cache-Control' = 'no-store'
        'Referrer-Policy' = 'no-referrer'
        'X-Content-Type-Options' = 'nosniff'
        'Content-Security-Policy' = "default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; frame-ancestors 'none'; base-uri 'none'"
    }
    try {
        $order = Get-BSCutSheetOrder $Token
        $hog = $false
        if (-not $order) { $order = Get-BSHogCutSheetOrder $Token; $hog = $true }
        $don = $false
        if (-not $order) {
            $order = Get-BSDonCutSheetOrder -Token $Token
            if ($order) { $don = $true; $hog = $order.Species -eq 'Hog' }
        }
        if (-not $order) { throw [UnauthorizedAccessException]::new('This cut-sheet link is invalid, expired, or no longer available. Contact the shop for a new link.') }
        if ($Method -eq 'POST') {
            $fields = ConvertFrom-BSCutSheetForm $Body
            if ([string]$fields.csrf -cne (Get-BSCutSheetHash "submit:$Token")) { throw [UnauthorizedAccessException]::new('Invalid form authorization. Reopen your email link and try again.') }
            try {
                if ($don) {
                    $values = ConvertTo-BSDonCutSheet -Fields $fields -Species $order.Species
                    Save-BSDonCutSheet -Token $Token -Values $values -Species $order.Species
                }
                elseif ($hog) {
                    $values = ConvertTo-BSHogCutSheet -Fields $fields -Portion $order.HogPortion
                    Save-BSHogCutSheet -Token $Token -Values $values
                }
                else {
                    $values = ConvertTo-BSBeefCutSheet $fields
                    Save-BSBeefCutSheet -Token $Token -Values $values
                }
                $status = 303
                $headers.Location = "/butchershop-cutsheet/$Token"
            }
            catch [ArgumentException] {
                $status = 400
                $renderer = if ($don) { 'Get-BSDonCutSheetFormHtml' } elseif ($hog) { 'Get-BSHogCutSheetHtml' } else { 'Get-BSBeefCutSheetHtml' }
                $html = & $renderer -Order $order -Token $Token -Fields $fields -Notice $_.Exception.Message -ErrorNotice
            }
        }
        else {
            $notice = if ($order.SavedOrderId) { 'Your cutting sheet has been saved. You may review or update it below.' } else { '' }
            $renderer = if ($don) { 'Get-BSDonCutSheetFormHtml' } elseif ($hog) { 'Get-BSHogCutSheetHtml' } else { 'Get-BSBeefCutSheetHtml' }
            $html = & $renderer -Order $order -Token $Token -Notice $notice
        }
    }
    catch [UnauthorizedAccessException] {
        $status = 404
        $html = '<!doctype html><html lang="en"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Cut sheet unavailable</title><h1>Cut sheet unavailable</h1><p>' + [Net.WebUtility]::HtmlEncode($_.Exception.Message) + '</p></html>'
    }
    catch [ArgumentException] {
        $status = 400
        $html = '<!doctype html><html lang="en"><title>Invalid form</title><h1>Invalid form</h1><p>' + [Net.WebUtility]::HtmlEncode($_.Exception.Message) + '</p></html>'
    }
    catch {
        Write-Error -Message "Cut-sheet operation failed: $($_.Exception.Message)" -ErrorAction Continue
        $status = 500
        $html = '<!doctype html><html lang="en"><title>Cut sheet error</title><h1>Unable to load or save the cut sheet</h1><p>Nothing is confirmed saved. Please try again or contact the shop.</p></html>'
    }
    New-PSUApiResponse -StatusCode $status -ContentType 'text/html; charset=utf-8' -Body $html -Headers $headers
}

function Invoke-BSBeefCutSheetApi {
    [CmdletBinding()]
    param([string]$Token, [ValidateSet('GET','POST')][string]$Method, [string]$Body)
    Invoke-BSCutSheetApi @PSBoundParameters
}

. (Join-Path $PSScriptRoot 'HogCutSheet.ps1')
. (Join-Path $PSScriptRoot 'DonPrintCutSheet.ps1')
. (Join-Path $PSScriptRoot 'DonCutSheet.ps1')
. (Join-Path $PSScriptRoot 'PrintCutSheet.ps1')

Export-ModuleMember -Function New-BSBeefCutSheetLink,New-BSHogCutSheetLink,New-BSDonBeefCutSheetLink,New-BSDonHogCutSheetLink,Invoke-BSCutSheetApi,Invoke-BSBeefCutSheetApi,Invoke-BSCutSheetPrintApi
