BeforeAll {
    $appRoot = Join-Path $PSScriptRoot '..\src\PowerShellUniversal.Apps.ButcherShop'
    Import-Module 'C:\Program Files (x86)\Universal\Modules\Universal\Devolutions.PowerShellUniversal.psd1' -ErrorAction Stop
    $beefFields = @(
        'CutFor','Phone','BeefFrom','RibSteakThicknessIn','RibSteakPerPackage','RibEyeThicknessIn','RibEyePerPackage',
        'RibRoastChoice','RibRoastLbsPerRoast','ChuckRoastLbsPerRoast','ArmEnglishRoastLbsPerRoast',
        'BeefShortRibsChoice','BeefShortRibsLbsPerPackage','BeefShortRibsPackagesWanted',
        'TBoneThicknessIn','TBonePerPackage','PorterhouseThicknessIn','PorterhousePerPackage',
        'SirloinThicknessIn','SirloinPerPackage','RoundTipChoice','RoundTipRoastLbsEach','RoundTipSteakThicknessIn',
        'RoundTipSteakPerPackage','RoundSteakChoice','RoundSteakThicknessIn','PlainRoundSteakWholePerPackage',
        'PlainRoundSteakHalfPerPackage','CubedSteakServingSizePerPackage','TopRoundLbsPerRoast','BottomRoundLbsPerRoast',
        'EyeOfRoundLbsPerRoast','RumpRoastChoice','RumpRoastLbsPerRoast','PotRoastChoice','PotRoastLbsPerRoast',
        'StewMeatChoice','StewMeatLbsPerPackage','StewMeatTotalPackages','SoupBoilingBonesChoice','SoupBoilingBonesTotalPackages',
        'PlateBoilChoice','PlateBoilTotalPackages','ShankCrossCutChoice','ShankCrossCutTotalPackages','CircleChoice',
        'GroundBeefLbsPerPackage','PattiesPerPackage','HowMuchMadeInPattiesLbs','SpecialInstructions'
    )
    $hogFields = @(
        'CutFor','Phone','PorkFrom','HogChoice','PorkChopsThicknessIn','PorkChopsPerPackage','PorkLoinRoastLbsPerRoast',
        'ShoulderChoice','ShoulderRoastsLbsPerRoast','ShoulderSteaksThicknessIn','ShoulderSteaksPerPackage','PicnicHamWholeHalfSliced',
        'SpareRibsChoice','SpareRibsLbsPerCut','SpareRibsPiecesPerPackage','SpareRibsWholeSlabPerPackage','HamChoice',
        'CuredHamPortion','CuredHamSliceStyle','CuredHamSlicesPerPackage','FreshLegPortion','FreshLegCutIntoRoastsLbs',
        'FreshLegProcessStyle','FreshLegSlicesOrSteaksPerPackage','BaconChoice','BaconLbsPerPackage','BaconSliceThickness',
        'HamHocksChoice','PutHamHocksIntoSausage','SausageSeasoning','SausageBulk','SausageBulkLbsPerPackage',
        'SausageRegularCased','SausageRegularCasedLbsPerPackage','SausageSmallLink','SausageSmallLinkLbsPerPackage',
        'SausageNotes','LiverChoice','HeartChoice','TongueChoice','SpecialInstructions'
    )
    function Invoke-DonTestSql {
        param([string]$Query)
        $output = $Query | sqlite3 -batch -bail -json $script:testDatabase
        if ($LASTEXITCODE -ne 0) { throw 'Don fixture SQL failed.' }
        if ($output) { $output | ConvertFrom-Json }
    }
}

Describe 'Saved Don beef and hog print views' {
    BeforeEach {
        $script:testDatabase = Join-Path $TestDrive "$([guid]::NewGuid()).db"
        Invoke-DonTestSql @"
CREATE TABLE Customers(CustomerId INTEGER PRIMARY KEY,FirstName TEXT,LastName TEXT,Phone TEXT);
CREATE TABLE Orders(OrderId INTEGER PRIMARY KEY,CustomerId INTEGER,Species TEXT,Portion TEXT,SlotDate TEXT,SlotShop TEXT,Status TEXT);
CREATE TABLE DonBeefCutSheets(OrderId INTEGER PRIMARY KEY,$(($beefFields | ForEach-Object { "$_ TEXT" }) -join ','));
CREATE TABLE DonPorkCutSheets(OrderId INTEGER PRIMARY KEY,$(($hogFields | ForEach-Object { "$_ TEXT" }) -join ','));
INSERT INTO Customers VALUES(1,'Sample','Customer','555-0100');
INSERT INTO Orders VALUES(1,1,'Beef','Whole','2030-12-11','Don','Confirmed');
INSERT INTO Orders VALUES(2,1,'Hog','Half','2030-12-11','Don','Confirmed');
"@
        Import-Module (Join-Path $appRoot 'cutsheets' 'ButcherShop.CutSheets.psd1') -ArgumentList $script:testDatabase -Force
        # Create the existing McConnell storage without authorizing a Don email link.
        & (Get-Module ButcherShop.CutSheets) { Initialize-BSCutSheetStorage }
    }
    It 'prints every saved beef field without changing the sheet, order or email links' {
        $values = ($beefFields | ForEach-Object { "'Answer-$_'" }) -join ','
        Invoke-DonTestSql "INSERT INTO DonBeefCutSheets(OrderId,$($beefFields -join ',')) VALUES(1,$values);"
        Invoke-DonTestSql "UPDATE DonBeefCutSheets SET RoundSteakChoice='HalfPlainHalfCubed',GroundBeefLbsPerPackage='0',SpecialInstructions='First line <script>bad</script>' WHERE OrderId=1;"
        $before = Invoke-DonTestSql 'SELECT * FROM DonBeefCutSheets;' | ConvertTo-Json -Compress
        $response = Invoke-BSCutSheetPrintApi -OrderId 1 -Roles ButcherShop
        $response.StatusCode | Should -Be 200
        $response.Body | Should -Match 'Don&rsquo;s Custom Meats'
        $response.Body | Should -Match 'Order #1 \| Whole beef \| 2030-12-11 \| Confirmed'
        foreach ($field in $beefFields | Where-Object { $_ -ne 'SpecialInstructions' }) {
            $response.Body | Should -Match "data-field=`"$field`""
        }
        $response.Body | Should -Match 'Half plain / half cubed'
        $response.Body | Should -Match '<dd>0</dd>'
        $response.Body | Should -Match 'First line &lt;script&gt;bad&lt;/script&gt;'
        $response.Body | Should -Not -Match '<(?:form|input|textarea|select)\b|Submit Cut Sheet|/butchershop-cutsheet/'
        (Invoke-DonTestSql 'SELECT * FROM DonBeefCutSheets;' | ConvertTo-Json -Compress) | Should -Be $before
        (Invoke-DonTestSql 'SELECT Status FROM Orders WHERE OrderId=1;').Status | Should -Be Confirmed
        (Invoke-DonTestSql 'SELECT count(*) AS Count FROM BSCutSheetLinks;').Count | Should -Be 0
    }
    It 'prints every saved hog field with readable labels, explicit no choices and booked portion' {
        $values = ($hogFields | ForEach-Object { "'Answer-$_'" }) -join ','
        Invoke-DonTestSql "INSERT INTO DonPorkCutSheets(OrderId,$($hogFields -join ',')) VALUES(2,$values);"
        Invoke-DonTestSql @'
UPDATE DonPorkCutSheets SET HogChoice='Whole',HamChoice='CuredSmoked',FreshLegProcessStyle='CubedPorkSteaks',
SausageSeasoning='SaltPepper',SausageBulk='1',SausageRegularCased='0',SausageSmallLink='1',
PutHamHocksIntoSausage='0',LiverChoice='YesSliced',SausageNotes='Keep <flavors> separate.' WHERE OrderId=2;
'@
        $response = Invoke-BSCutSheetPrintApi -OrderId 2 -Roles Administrator
        $response.StatusCode | Should -Be 200
        $response.Body | Should -Match 'Order #2 \| Half hog'
        foreach ($field in $hogFields | Where-Object { $_ -ne 'SpecialInstructions' }) {
            $response.Body | Should -Match "data-field=`"$field`""
        }
        $response.Body | Should -Match 'Saved sheet portion</dt><dd>Whole'
        $response.Body | Should -Match 'Cured &amp; smoked'
        $response.Body | Should -Match 'Cubed pork steaks'
        $response.Body | Should -Match 'Salt &amp; pepper'
        $response.Body | Should -Match 'Keep &lt;flavors&gt; separate.'
        $response.Body | Should -Match 'data-field="SausageRegularCased"><dt>Regular cased sausage</dt><dd>No'
        $response.Body | Should -Match 'data-field="SausageSmallLink"><dt>Small links</dt><dd>Yes'
        $response.Body | Should -Not -Match '<(?:form|input|textarea|select)\b|Legacy sausage'
        ($response.Headers | Where-Object Key -eq 'Content-Security-Policy').Value | Should -Match "form-action 'none'.*script-src 'sha256-"
    }
    It 'reports unsubmitted sheets and shows null choices as not specified without inventing answers' {
        foreach ($id in @(1,2)) {
            $response = Invoke-BSCutSheetPrintApi -OrderId $id -Roles ButcherShop
            $response.StatusCode | Should -Be 404
            $response.Body | Should -Match 'not submitted yet'
        }
        Invoke-DonTestSql "INSERT INTO DonPorkCutSheets(OrderId,CutFor) VALUES(2,'Saved Customer');"
        $response = Invoke-BSCutSheetPrintApi -OrderId 2 -Roles ButcherShop
        $response.StatusCode | Should -Be 200
        $response.Body | Should -Match 'Sausage seasoning</dt><dd>Not specified'
        $response.Body | Should -Match 'Bulk sausage</dt><dd>Not specified'
    }
    It 'preserves free-text answers even when they match a stored option code' {
        Invoke-DonTestSql "INSERT INTO DonPorkCutSheets(OrderId,CutFor,SausageNotes,SpecialInstructions) VALUES(2,'SweetItalian','SaltPepper','AllPlain');"
        $response = Invoke-BSCutSheetPrintApi -OrderId 2 -Roles ButcherShop
        $response.StatusCode | Should -Be 200
        $response.Body | Should -Match 'Cut for</dt><dd>SweetItalian'
        $response.Body | Should -Match 'Sausage notes</dt><dd>SaltPepper'
        $response.Body | Should -Match 'print-instructions">AllPlain'
    }
    It 'denies nonstaff and canceled or unconfirmed orders even when a saved sheet exists' {
        Invoke-DonTestSql 'INSERT INTO DonBeefCutSheets(OrderId) VALUES(1); INSERT INTO DonPorkCutSheets(OrderId) VALUES(2);'
        foreach ($id in @(1,2)) {
            (Invoke-BSCutSheetPrintApi -OrderId $id -Roles Customer).StatusCode | Should -Be 403
            foreach ($status in @('Cancelled','Received')) {
                Invoke-DonTestSql "UPDATE Orders SET Status='$status' WHERE OrderId=$id;"
                (Invoke-BSCutSheetPrintApi -OrderId $id -Roles ButcherShop).StatusCode | Should -Be 404
            }
        }
    }
    It 'does not expose a Don sheet after shop or species reassignment' {
        Invoke-DonTestSql 'INSERT INTO DonBeefCutSheets(OrderId) VALUES(1);'
        Invoke-DonTestSql "UPDATE Orders SET SlotShop='McConnell' WHERE OrderId=1;"
        (Invoke-BSCutSheetPrintApi -OrderId 1 -Roles ButcherShop).StatusCode | Should -Be 404
        Invoke-DonTestSql "UPDATE Orders SET SlotShop='Don',Species='Hog' WHERE OrderId=1;"
        (Invoke-BSCutSheetPrintApi -OrderId 1 -Roles ButcherShop).StatusCode | Should -Be 404
    }
    It 'logs missing Don storage as an error, not a successful blank cutorder' {
        Invoke-DonTestSql 'DROP TABLE DonPorkCutSheets;'
        Mock Write-Error {} -ModuleName ButcherShop.CutSheets
        (Invoke-BSCutSheetPrintApi -OrderId 2 -Roles ButcherShop).StatusCode | Should -Be 500
        Should -Invoke Write-Error -ModuleName ButcherShop.CutSheets -Times 1
    }
    It 'renders the actual PSU view button for both shops using the unique action field' {
        $pagePath = Join-Path $appRoot 'dashboards\ButcherShop\pages\slotadmin.ps1'
        $tokens=$null; $errors=$null
        $ast = [Management.Automation.Language.Parser]::ParseFile($pagePath,[ref]$tokens,[ref]$errors)
        $errors.Count | Should -Be 0
        $column = $ast.FindAll({
            param($node)
            $node -is [Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'New-UDTableColumn' -and
                $node.Extent.Text -match "-Id 'cutorder-action'"
        },$true) | Select-Object -First 1
        $column.Extent.Text | Should -Match '-Property CutorderAction'
        $renderAst = $column.Find({ param($node) $node -is [Management.Automation.Language.ScriptBlockExpressionAst] },$true)
        $render = [scriptblock]::Create($renderAst.ScriptBlock.Extent.Text.TrimStart('{').TrimEnd('}'))
        foreach ($shop in @('Don','McConnell')) {
            $EventData = [pscustomobject]@{OrderId=2;SlotShop=$shop;Species='Hog'}
            $button = & $render
            $button.type | Should -Be 'mu-button'
            $button.text | Should -Be 'View Cutorder'
            $button.href | Should -Be '/butchershop-cutorder/2/print'
            $button.target | Should -Be '_blank'
        }
    }
}
