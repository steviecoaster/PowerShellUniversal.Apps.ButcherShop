BeforeAll {
    $appRoot = Join-Path $PSScriptRoot '..\src\PowerShellUniversal.Apps.ButcherShop'
    $modulePath = Join-Path $appRoot 'cutsheets' 'ButcherShop.CutSheets.psd1'
    Import-Module 'C:\Program Files (x86)\Universal\Modules\Universal\Devolutions.PowerShellUniversal.psd1' -ErrorAction Stop

    function Invoke-TestSql {
        param([string]$Query)
        $output = $Query | sqlite3 -batch -bail -json $script:testDatabase
        if ($LASTEXITCODE -ne 0) { throw 'Fixture SQL failed.' }
        if ($output) { $output | ConvertFrom-Json }
    }
    function New-TestForm {
        param([hashtable]$Changes = @{})
        $fields = @{
            csrf = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes("submit:$script:token"))).ToLowerInvariant()
            CustomerName = "Test O'Brien"; Phone = '555-0100'; FairNumber = '42'; Address = 'Test address'
            CallWhenReady = '1'; HangingWeight = '350.5'; SteaksPerPackage = '2'; SteakThickness = '1 inch'
            ArmRoastSizeLbs = '3'; ChuckRoastSizeLbs = '4'; RumpRoastSizeLbs = '0'; TipRoastSizeLbs = '2.5'
            RoundSteaksPerPackage = '2'; RoundSteakTenderized = '1'; ShortRibs = '1'; StewMeat = '0'
            BulkGroundPkgSizeLbs = '1'; Patties = '1'; PattySize = '1/4'
            Liver = '0'; Heart = '1'; Tongue = '0'; SoupBones = '1'; SpecialInstructions = 'Please label packages.'
        }
        foreach ($key in $Changes.Keys) { $fields[$key] = $Changes[$key] }
        ($fields.GetEnumerator() | ForEach-Object { [Net.WebUtility]::UrlEncode($_.Key) + '=' + [Net.WebUtility]::UrlEncode([string]$_.Value) }) -join '&'
    }
    function New-TestHogForm {
        param([hashtable]$Changes = @{})
        $fields = @{
            csrf = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes("submit:$script:token"))).ToLowerInvariant()
            CustomerName = "Hog O'Brien"; Phone = '555-0100'; FairNumber = '24'; Source = 'Custom'
            HangingWeight = '200.5'; PorkChopsPerPackage = '2'; ChopThickness = '1 inch'; ChopStyle = 'Fresh'
            LoinRoastSizeLbs = '3'; BaconStyle = 'CuredSmoked'; CountryStyleRibs = '1'; SpareRibsStyle = 'Slab'
            HamStyle = 'CuredSmoked'; HamSizeLbs = ''; HamCut = 'Halved'; ShoulderRoastSizeLbs = '4'
            ShoulderSlicesPerPackage = '0'; GroundPork = '0'; RegularBulk = '1'; HotItalianBigLinks = '1'
            SpecialInstructions = 'Keep flavors separate.'
        }
        foreach ($key in $Changes.Keys) {
            if ($null -eq $Changes[$key]) { $fields.Remove($key) }
            else { $fields[$key] = $Changes[$key] }
        }
        ($fields.GetEnumerator() | ForEach-Object { [Net.WebUtility]::UrlEncode($_.Key) + '=' + [Net.WebUtility]::UrlEncode([string]$_.Value) }) -join '&'
    }
}

Describe 'PDF-style McConnell beef and hog cutting sheets' {
    BeforeEach {
        $script:testDatabase = Join-Path $TestDrive "$([guid]::NewGuid()).db"
        Invoke-TestSql @'
CREATE TABLE Customers(CustomerId INTEGER PRIMARY KEY,FirstName TEXT,LastName TEXT,Phone TEXT);
CREATE TABLE Orders(OrderId INTEGER PRIMARY KEY,CustomerId INTEGER,Species TEXT,Portion TEXT,SlotDate TEXT,SlotShop TEXT,Status TEXT);
CREATE TABLE DonBeefCutSheets(OrderId INTEGER PRIMARY KEY);
INSERT INTO Customers VALUES(1,'Sample','Customer','555-0100');
INSERT INTO Orders VALUES(1,1,'Beef','Half','2030-01-10','McConnell','Confirmed');
INSERT INTO Orders VALUES(2,1,'Beef','Whole','2030-01-10','Don','Confirmed');
INSERT INTO Orders VALUES(3,1,'Hog','Whole','2030-01-10','McConnell','Confirmed');
INSERT INTO Orders VALUES(4,1,'Hog','Half','2030-01-10','McConnell','Confirmed');
'@
        Import-Module $modulePath -ArgumentList $script:testDatabase -Force
        $script:link = New-BSBeefCutSheetLink -OrderId 1
        $script:token = $script:link.Split('/')[-1]
    }
    It 'uses a random private link, stores only its hash, and rejects other shops/species' {
        $script:link | Should -Match '^https://psu.willywonka.dev/butchershop-cutsheet/[a-f0-9]{64}$'
        (Invoke-TestSql 'SELECT TokenHash FROM BSCutSheetLinks;').TokenHash | Should -Not -Be $script:token
        (New-BSBeefCutSheetLink -OrderId 1) | Should -Not -Be $script:link
        { New-BSBeefCutSheetLink -OrderId 2 } | Should -Throw '*McConnell beef*'
        { New-BSBeefCutSheetLink -OrderId 3 } | Should -Throw '*McConnell beef*'
        { New-BSBeefCutSheetLink -OrderId 1 -BaseUrl 'http://example.test' } | Should -Throw '*HTTPS*'
    }
    It 'renders all PDF fields, prefilled customer and fixed Whole/Half portion, with private response headers' {
        $response = Invoke-BSBeefCutSheetApi -Token $script:token -Method GET
        $response.StatusCode | Should -Be 200
        $response.Body | Should -Match 'McConnell&rsquo;s Market'
        $response.Body | Should -Match 'Sample Customer'
        $response.Body | Should -Match 'name="Address"'
        $response.Body | Should -Match 'name="FairNumber"'
        $response.Body | Should -Match 'name="HangingWeight"'
        $response.Body | Should -Not -Match 'Front Quarter|Hind Quarter|\{\{\w+\}\}'
        ($response.Headers | Where-Object Key -eq 'Cache-Control').Value | Should -Be 'no-store'
        ($response.Headers | Where-Object Key -eq 'Content-Security-Policy').Value | Should -Match "form-action 'self'"
    }
    It 'persists every cut and PDF header field and reloads the saved answers' {
        $response = Invoke-BSBeefCutSheetApi -Token $script:token -Method POST -Body (New-TestForm)
        $response.StatusCode | Should -Be 303
        ($response.Headers | Where-Object Key -eq Location).Value | Should -Be "/butchershop-cutsheet/$script:token"
        (Invoke-BSBeefCutSheetApi -Token $script:token -Method GET).Body | Should -Match 'has been saved'
        $saved = Invoke-TestSql 'SELECT * FROM McConnellBeefCutSheets;'
        $saved.CustomerName | Should -Be "Test O'Brien"
        $saved.BeefPortion | Should -Be Half
        $saved.PattySize | Should -Be '1/4'
        $saved.HangingWeight | Should -Be 350.5
        $saved.ArmRoastSizeLbs | Should -Be 3
        $saved.SpecialInstructions | Should -Be 'Please label packages.'
        (Invoke-TestSql 'SELECT * FROM BSMcConnellBeefDetails;').Address | Should -Be 'Test address'
        (Invoke-BSBeefCutSheetApi -Token $script:token -Method GET).Body | Should -Match 'value="350.5"'
    }
    It 'updates all existing cut choices, ignores forged order/portion, and preserves optional nulls' {
        Invoke-BSBeefCutSheetApi -Token $script:token -Method POST -Body (New-TestForm) | Out-Null
        $response = Invoke-BSBeefCutSheetApi -Token $script:token -Method POST -Body (New-TestForm @{
            OrderId = '2'; BeefPortion = 'Whole'; SteaksPerPackage = '0'; SteakThickness = ''
            HangingWeight = ''; ArmRoastSizeLbs = '0'; Patties = '0'; PattySize = ''; Liver = '1'
        })
        $response.StatusCode | Should -Be 303
        $saved = Invoke-TestSql 'SELECT * FROM McConnellBeefCutSheets;'
        $saved.OrderId | Should -Be 1
        $saved.BeefPortion | Should -Be Half
        $saved.SteaksPerPackage | Should -Be 0
        $saved.ArmRoastSizeLbs | Should -Be 0
        $saved.Liver | Should -Be 1
        $saved.PattySize | Should -BeNullOrEmpty
        $saved.HangingWeight | Should -BeNullOrEmpty
    }
    It 'rejects invalid capacity-like numbers and required choices without saving, preserving entered answers safely' {
        foreach ($changes in @(@{ SteaksPerPackage = '-1' }, @{ SteaksPerPackage = '1.5' }, @{ ArmRoastSizeLbs = '0.3' }, @{ Patties = '1'; PattySize = '' }, @{ Liver = '' })) {
            $response = Invoke-BSBeefCutSheetApi -Token $script:token -Method POST -Body (New-TestForm $changes)
            $response.StatusCode | Should -Be 400
            $response.Body | Should -Match 'notice error'
        }
        (Invoke-TestSql 'SELECT count(*) AS Count FROM McConnellBeefCutSheets;').Count | Should -Be 0
        $response = Invoke-BSBeefCutSheetApi -Token $script:token -Method POST -Body (New-TestForm @{ CustomerName = '<script>alert(1)</script>'; Liver = '' })
        $response.Body | Should -Match '&lt;script&gt;'
        $response.Body | Should -Not -Match '<script>'
    }
    It 'rejects unknown, expired, canceled and tampered form links without changing orders' {
        (Invoke-BSBeefCutSheetApi -Token ('0' * 64) -Method GET).StatusCode | Should -Be 404
        (Invoke-BSBeefCutSheetApi -Token "' OR 1=1" -Method GET).StatusCode | Should -Be 404
        (Invoke-BSBeefCutSheetApi -Token $script:token -Method POST -Body (New-TestForm @{ csrf = 'wrong' })).StatusCode | Should -Be 404
        Invoke-TestSql "UPDATE BSCutSheetLinks SET ExpiresAt=datetime('now','-1 day');"
        (Invoke-BSBeefCutSheetApi -Token $script:token -Method GET).StatusCode | Should -Be 404
        Invoke-TestSql "UPDATE BSCutSheetLinks SET ExpiresAt=datetime('now','+1 day'); UPDATE Orders SET Status='Cancelled' WHERE OrderId=1;"
        (Invoke-BSBeefCutSheetApi -Token $script:token -Method POST -Body (New-TestForm)).StatusCode | Should -Be 404
        (Invoke-TestSql 'SELECT count(*) AS Count FROM McConnellBeefCutSheets;').Count | Should -Be 0
    }
    It 'rejects duplicate and oversized form payloads explicitly' {
        (Invoke-BSBeefCutSheetApi -Token $script:token -Method POST -Body ((New-TestForm) + '&Liver=1')).StatusCode | Should -Be 400
        (Invoke-BSBeefCutSheetApi -Token $script:token -Method POST -Body ('x' * 32769)).StatusCode | Should -Be 400
    }
    It 'uses the secure URL in confirmation email rendering while preserving other shop links' {
        . (Join-Path $PSScriptRoot '..\..\..\ButcherShop\ButcherShop\functions\private\Resolve-EmailTemplate.ps1')
        $order = [pscustomobject]@{ OrderId = 1; SlotShop = 'McConnell'; CutSheetUrl = $script:link }
        Resolve-EmailTemplate -Template '<a href="{{CutSheetUrl}}">Cut sheet</a>' -Data $order | Should -Be "<a href=`"$script:link`">Cut sheet</a>"
        Resolve-EmailTemplate -Template '{{CutSheetUrl}}' -Data ([pscustomobject]@{OrderId=2;SlotShop='Don'}) | Should -Match '/cutorder/2$'
        $order.CutSheetUrl = 'javascript:alert(1)'
        { Resolve-EmailTemplate -Template '{{CutSheetUrl}}' -Data $order } | Should -Throw '*HTTPS*'
    }
    It 'registers only the token-authorized cut-sheet route as anonymous' {
        function New-PSUEndpoint {
            param([string]$Url,[string[]]$Method,[switch]$Authentication,[scriptblock]$Endpoint)
            [pscustomobject]@{Url=$Url;Method=$Method;Authentication=[bool]$Authentication;Endpoint=$Endpoint}
        }
        $routes = @(. (Join-Path $appRoot '.universal\endpoints.ps1'))
        $cutSheet = $routes | Where-Object Url -eq '/butchershop-cutsheet/:token'
        $cutSheet.Authentication | Should -BeFalse
        $cutSheet.Method | Should -Contain POST
        @($routes | Where-Object { $_.Url -like '/butchershop-calendarkit/*' -and -not $_.Authentication }).Count | Should -Be 0
        $cutSheet.Endpoint.ToString() | Should -Match "'cutsheets' 'ButcherShop.CutSheets.psd1'"
    }
    It 'routes a secure hog link to the hog PDF form without affecting beef links' {
        $script:token = (New-BSHogCutSheetLink -OrderId 4).Split('/')[-1]
        $response = Invoke-BSCutSheetApi -Token $script:token -Method GET
        $response.StatusCode | Should -Be 200
        $response.Body | Should -Match 'Hog Cutting Sheet'
        $response.Body | Should -Match 'Sweet Italian'
        $response.Body | Should -Match 'Custom or Ours'
        $response.Body | Should -Match 'aria-label="Half hog"'
        $response.Body | Should -Not -Match '\{\{\w+\}\}'
        { New-BSHogCutSheetLink -OrderId 1 } | Should -Throw '*hog order*'
        { New-BSHogCutSheetLink -OrderId 2 } | Should -Throw '*hog order*'
    }
    It 'saves all hog fields with exact sausage flavor/format pairs and reloads them' {
        $script:token = (New-BSHogCutSheetLink -OrderId 4).Split('/')[-1]
        (Invoke-BSCutSheetApi -Token $script:token -Method POST -Body (New-TestHogForm)).StatusCode | Should -Be 303
        $saved = Invoke-TestSql 'SELECT * FROM McConnellHogCutSheets WHERE OrderId=4;'
        $saved.CustomerName | Should -Be "Hog O'Brien"
        $saved.HogPortion | Should -Be Half
        $saved.ChopStyle | Should -Be Fresh
        $saved.PorkChopsPerPackage | Should -Be 2
        $saved.HamHalved | Should -Be 1
        $saved.SausageRegular | Should -Be 1
        $saved.SausageHotItalian | Should -Be 1
        $details = Invoke-TestSql 'SELECT * FROM BSMcConnellHogDetails WHERE OrderId=4;'
        $details.FairNumber | Should -Be '24'
        $details.Source | Should -Be Custom
        $pairs = @($details.SausageChoices | ConvertFrom-Json)
        $pairs.Count | Should -Be 2
        $pairs | Should -Contain RegularBulk
        $pairs | Should -Contain HotItalianBigLinks
        $pairs | Should -Not -Contain HotItalianBulk
        $html = (Invoke-BSCutSheetApi -Token $script:token -Method GET).Body
        $html | Should -Match 'name="RegularBulk" value="1" checked'
        $html | Should -Match 'name="HotItalianBigLinks" value="1" checked'
        $html | Should -Not -Match 'name="HotItalianBulk" value="1" checked'
    }
    It 'enforces the two-choice half hog limit but permits three choices on a whole hog' {
        $script:token = (New-BSHogCutSheetLink -OrderId 4).Split('/')[-1]
        $body = New-TestHogForm @{SweetItalianBulk='1'}
        (Invoke-BSCutSheetApi -Token $script:token -Method POST -Body $body).StatusCode | Should -Be 400
        (Invoke-TestSql 'SELECT count(*) AS Count FROM McConnellHogCutSheets;').Count | Should -Be 0
        $script:token = (New-BSHogCutSheetLink -OrderId 3).Split('/')[-1]
        (Invoke-BSCutSheetApi -Token $script:token -Method POST -Body (New-TestHogForm @{SweetItalianBulk='1'})).StatusCode | Should -Be 303
    }
    It 'updates all hog choices, clears sausage when ground pork is chosen, and keeps booked portion' {
        $script:token = (New-BSHogCutSheetLink -OrderId 4).Split('/')[-1]
        Invoke-BSCutSheetApi -Token $script:token -Method POST -Body (New-TestHogForm) | Out-Null
        $body = New-TestHogForm @{
            GroundPork='1';RegularBulk=$null;HotItalianBigLinks=$null;NoShoulder='1';NoLoinRoast='1'
            HogPortion='Whole';OrderId='3';ChopStyle='CuredSmoked';BaconStyle='FreshSide';HamCut='Whole'
            SpareRibsStyle='Quartered';Source='Ours'
        }
        (Invoke-BSCutSheetApi -Token $script:token -Method POST -Body $body).StatusCode | Should -Be 303
        $saved = Invoke-TestSql 'SELECT * FROM McConnellHogCutSheets WHERE OrderId=4;'
        $saved.HogPortion | Should -Be Half
        $saved.SausageRegular | Should -Be 0
        $saved.GroundPork | Should -Be 1
        $saved.ShoulderRoastSizeLbs | Should -Be 0
        $saved.LoinRoastSizeLbs | Should -Be 0
        $saved.BaconStyle | Should -Be FreshSide
        $saved.HamWhole | Should -Be 1
        $saved.HamHalved | Should -Be 0
        (Invoke-TestSql 'SELECT SausageChoices FROM BSMcConnellHogDetails WHERE OrderId=4;').SausageChoices | Should -Be '[]'
    }
    It 'rejects contradictory, invalid or incomplete hog choices and preserves safe entered values' {
        $script:token = (New-BSHogCutSheetLink -OrderId 4).Split('/')[-1]
        foreach ($changes in @(@{GroundPork='1'},@{Source='Unknown'},@{PorkChopsPerPackage='1.5'},@{HamStyle='Fresh';HamSizeLbs=''},
            @{LoinRoastSizeLbs='0'},@{ChopThickness=''},@{GroundPork='0';RegularBulk=$null;HotItalianBigLinks=$null})) {
            (Invoke-BSCutSheetApi -Token $script:token -Method POST -Body (New-TestHogForm $changes)).StatusCode | Should -Be 400
        }
        $response = Invoke-BSCutSheetApi -Token $script:token -Method POST -Body (New-TestHogForm @{CustomerName='<script>bad</script>';Source='invalid'})
        $response.Body | Should -Match '&lt;script&gt;'
        $response.Body | Should -Not -Match '<script>'
        (Invoke-TestSql 'SELECT count(*) AS Count FROM McConnellHogCutSheets;').Count | Should -Be 0
    }
    It 'invalidates hog links on cancellation, reassignment or expiry' {
        $script:token = (New-BSHogCutSheetLink -OrderId 4).Split('/')[-1]
        Invoke-TestSql "UPDATE Orders SET SlotShop='Don' WHERE OrderId=4;"
        (Invoke-BSCutSheetApi -Token $script:token -Method GET).StatusCode | Should -Be 404
        Invoke-TestSql "UPDATE Orders SET SlotShop='McConnell',Status='Cancelled' WHERE OrderId=4;"
        (Invoke-BSCutSheetApi -Token $script:token -Method POST -Body (New-TestHogForm)).StatusCode | Should -Be 404
        Invoke-TestSql "UPDATE Orders SET Status='Confirmed' WHERE OrderId=4; UPDATE BSCutSheetLinks SET ExpiresAt=datetime('now','-1 day');"
        (Invoke-BSCutSheetApi -Token $script:token -Method GET).StatusCode | Should -Be 404
    }
    It 'prints saved beef as static encoded answers with booking identity and no editing capability' {
        $instructions = "First line <script>bad</script>`n" + ('Long instructions. ' * 100)
        Invoke-BSCutSheetApi -Token $script:token -Method POST -Body (New-TestForm @{ SpecialInstructions=$instructions }) | Out-Null
        $response = Invoke-BSCutSheetPrintApi -OrderId 1 -Roles ButcherShop
        $response.StatusCode | Should -Be 200
        $response.Body | Should -Match 'Saved cutorder &middot; Read-only'
        $response.Body | Should -Match 'Order #1 \| Half beef \| 2030-01-10 \| Confirmed'
        $response.Body | Should -Match 'Test O&#39;Brien'
        $response.Body | Should -Match 'class="print-value short">3</span>'
        $response.Body | Should -Match 'aria-label="Selected">&#9745;'
        $response.Body | Should -Match 'print-instructions">First line &lt;script&gt;bad&lt;/script&gt;'
        $response.Body | Should -Not -Match '<(?:form|input|select|textarea)\b|Submit Cut Sheet|name="csrf"|/butchershop-cutsheet/'
        $response.Body | Should -Match 'window.print\(\)'
        ($response.Headers | Where-Object Key -eq 'Content-Security-Policy').Value | Should -Match "form-action 'none'.*script-src 'sha256-"
        ($response.Headers | Where-Object Key -eq 'Cache-Control').Value | Should -Be 'no-store'
    }
    It 'prints exact hog sausage pairs without inventing combinations' {
        $script:token = (New-BSHogCutSheetLink -OrderId 4).Split('/')[-1]
        Invoke-BSCutSheetApi -Token $script:token -Method POST -Body (New-TestHogForm) | Out-Null
        $response = Invoke-BSCutSheetPrintApi -OrderId 4 -Roles Administrator
        $response.StatusCode | Should -Be 200
        $response.Body | Should -Match 'Half hog'
        $response.Body | Should -Match 'class="print-value">Cured - smoked bacon</span>'
        $response.Body | Should -Match 'aria-label="Selected">&#9745;</span> Bulk'
        $response.Body | Should -Match 'aria-label="Selected">&#9745;</span> Big Links'
        # Half portion, Regular Bulk and Hot Italian Big Links; no other boxes selected.
        ([regex]::Matches($response.Body, 'aria-label="Selected"')).Count | Should -Be 3
        $response.Body | Should -Not -Match '<(?:form|input|select|textarea)\b'
    }
    It 'authorizes staff before reading any sheet and validates order IDs' {
        foreach ($roles in @(@(), @('Customer'), @('OtherStaff'))) {
            (Invoke-BSCutSheetPrintApi -OrderId 1 -Roles $roles).StatusCode | Should -Be 403
        }
        foreach ($id in @('0','-1','1 OR 1=1','2147483648','abc')) {
            (Invoke-BSCutSheetPrintApi -OrderId $id -Roles ButcherShop).StatusCode | Should -Be 400
        }
    }
    It 'never prints an unsaved, canceled, unconfirmed, reassigned or nonexistent order' {
        $response = Invoke-BSCutSheetPrintApi -OrderId 1 -Roles ButcherShop
        $response.StatusCode | Should -Be 404
        $response.Body | Should -Match 'not submitted yet'
        Invoke-BSCutSheetApi -Token $script:token -Method POST -Body (New-TestForm) | Out-Null
        foreach ($change in @("Status='Cancelled'", "Status='Received'", "Status='Confirmed',SlotShop='Don'")) {
            Invoke-TestSql "UPDATE Orders SET $change WHERE OrderId=1;"
            (Invoke-BSCutSheetPrintApi -OrderId 1 -Roles ButcherShop).StatusCode | Should -Be 404
        }
        (Invoke-BSCutSheetPrintApi -OrderId 999 -Roles Administrator).StatusCode | Should -Be 404
    }
    It 'does not depend on email tokens or change any saved rows when printing' {
        Invoke-BSCutSheetApi -Token $script:token -Method POST -Body (New-TestForm) | Out-Null
        Invoke-TestSql 'DELETE FROM BSCutSheetLinks;'
        $before = Invoke-TestSql 'SELECT * FROM McConnellBeefCutSheets;' | ConvertTo-Json -Compress
        (Invoke-BSCutSheetPrintApi -OrderId 1 -Roles Administrator).StatusCode | Should -Be 200
        (Invoke-TestSql 'SELECT * FROM McConnellBeefCutSheets;' | ConvertTo-Json -Compress) | Should -Be $before
        (Invoke-TestSql 'SELECT count(*) AS Count FROM BSCutSheetLinks;').Count | Should -Be 0
    }
    It 'keeps legacy sausage warnings and known aggregate choices visible in print' {
        $script:token = (New-BSHogCutSheetLink -OrderId 4).Split('/')[-1]
        Invoke-BSCutSheetApi -Token $script:token -Method POST -Body (New-TestHogForm) | Out-Null
        Invoke-TestSql 'DELETE FROM BSMcConnellHogDetails WHERE OrderId=4;'
        $response = Invoke-BSCutSheetPrintApi -OrderId 4 -Roles ButcherShop
        $response.StatusCode | Should -Be 200
        $response.Body | Should -Match 'Legacy sausage selections: flavors \(Regular, Hot Italian\); formats \(Bulk, Big links\)'
        $response.Body | Should -Match '\.notice \{ display: flex; \}'
    }
    It 'logs database failures and returns an explicit error rather than an empty sheet' {
        Invoke-TestSql 'DROP TABLE McConnellBeefCutSheets;'
        Mock Write-Error {} -ModuleName ButcherShop.CutSheets
        (Invoke-BSCutSheetPrintApi -OrderId 1 -Roles ButcherShop).StatusCode | Should -Be 500
        Should -Invoke Write-Error -ModuleName ButcherShop.CutSheets -Times 1 -ParameterFilter { $Message -like 'Cutorder print view failed*' }
    }
    It 'registers an authenticated GET-only print route and a uniquely keyed staff action' {
        $endpoints = Get-Content (Join-Path $appRoot '.universal\endpoints.ps1') -Raw
        $endpoints | Should -Match "New-PSUEndpoint -Url '/butchershop-cutorder/:orderId/print' -Method 'GET' -Authentication"
        $page = Get-Content (Join-Path $appRoot 'dashboards\ButcherShop\pages\slotadmin.ps1') -Raw
        $page | Should -Match "-Property CutorderAction -Id 'cutorder-action'"
        $page | Should -Match '-Href "/butchershop-cutorder/\$cutorderId/print" -Target ''_blank'''
    }
}
