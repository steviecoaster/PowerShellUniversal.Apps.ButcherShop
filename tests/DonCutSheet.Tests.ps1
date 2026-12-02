BeforeAll {
    Import-Module 'C:\Program Files (x86)\Universal\Modules\Universal\Devolutions.PowerShellUniversal.psd1' -ErrorAction Stop
    $modulePath=Join-Path $PSScriptRoot '..' 'src' 'PowerShellUniversal.Apps.ButcherShop' 'cutsheets' 'ButcherShop.CutSheets.psd1'
    function Invoke-DonFormSql {
        param([string]$Query)
        $output=$Query | sqlite3 -batch -bail -json $script:testDatabase
        if ($LASTEXITCODE -ne 0) {throw 'Don form fixture SQL failed.'}
        if ($output) {($output | Out-String) | ConvertFrom-Json}
    }
    function New-DonForm {
        param([string]$Species,[hashtable]$Changes=@{})
        $fields=@{csrf=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes("submit:$script:token"))).ToLowerInvariant()}
        $definitions=& (Get-Module ButcherShop.CutSheets) {param($species) Get-BSDonCutSheetFields $species} $Species
        foreach($field in $definitions) {
            $fields[$field.Name]=switch($field.Type) {Choice {$field.Choices[0]} Integer {'2'} Decimal {'1.5'} default {"Answer $($field.Name)"}}
        }
        if($Species -eq 'Beef') {$fields.Remove('CircleChoice');$fields.OrganLiver='1';$fields.OrganHeart='1'}
        foreach($key in $Changes.Keys) {if($null -eq $Changes[$key]){$fields.Remove($key)}else{$fields[$key]=$Changes[$key]}}
        ($fields.GetEnumerator() | ForEach-Object {[Net.WebUtility]::UrlEncode($_.Key)+'='+[Net.WebUtility]::UrlEncode([string]$_.Value)}) -join '&'
    }
}

Describe 'Private Don beef and hog customer sheets' {
    BeforeEach {
        $script:testDatabase=Join-Path $TestDrive "$([guid]::NewGuid()).db"
        Invoke-DonFormSql @'
CREATE TABLE Customers(CustomerId INTEGER PRIMARY KEY,FirstName TEXT,LastName TEXT,Phone TEXT);
CREATE TABLE Orders(OrderId INTEGER PRIMARY KEY,CustomerId INTEGER,Species TEXT,Portion TEXT,SlotDate TEXT,SlotShop TEXT,Status TEXT);
INSERT INTO Customers VALUES(1,'Sample','Customer','555-0100');
INSERT INTO Orders VALUES(1,1,'Beef','Whole','2030-12-11','Don','Confirmed');
INSERT INTO Orders VALUES(2,1,'Hog','Half','2030-12-11','Don','Confirmed');
INSERT INTO Orders VALUES(3,1,'Beef','Whole','2030-12-11','McConnell','Confirmed');
'@
        Import-Module $modulePath -ArgumentList $script:testDatabase -Force
        $script:token=(New-BSDonBeefCutSheetLink -OrderId 1).Split('/')[-1]
    }
    It 'issues distinct private links for both Don species at the configured origin with only hashes stored' {
        $link=New-BSDonBeefCutSheetLink -OrderId 1 -BaseUrl 'https://new.example.test'
        $link | Should -Match '^https://new.example.test/butchershop-cutsheet/[a-f0-9]{64}$'
        $link.Split('/')[-1] | Should -Not -Be $script:token
        {New-BSDonBeefCutSheetLink -OrderId 3} | Should -Throw '*Don beef*'
        {New-BSDonHogCutSheetLink -OrderId 1} | Should -Throw '*Don hog*'
        (Invoke-DonFormSql 'SELECT TokenHash FROM BSCutSheetLinks LIMIT 1;').TokenHash | Should -Not -Be $script:token
        (Invoke-DonFormSql 'SELECT Shop FROM BSCutSheetLinkBindings LIMIT 1;').Shop | Should -Be Don
    }
    It 'renders prefilled PDF field groups, fixed portion, and no quarter booking choices' {
        $response=Invoke-BSCutSheetApi -Token $script:token -Method GET
        $response.StatusCode | Should -Be 200
        $response.Body | Should -Match 'Sample Customer'
        $response.Body | Should -Match 'Whole beef'
        $response.Body | Should -Match 'name="ArmEnglishRoastBoneChoice"'
        $response.Body | Should -Match 'name="OrganLiver"'
        $response.Body | Should -Not -Match '\{\{\w+\}\}|Quarter Beef|name="BeefPortion"'
        ($response.Headers | Where-Object Key -eq 'Content-Security-Policy').Value | Should -Match "form-action 'self'"
        $script:token=(New-BSDonHogCutSheetLink -OrderId 2).Split('/')[-1]
        $response=Invoke-BSCutSheetApi -Token $script:token -Method GET
        $response.Body | Should -Match 'Half hog'
        $response.Body | Should -Match 'name="FreshLegProcessStyle"'
        $response.Body | Should -Match 'name="PorkChopsThicknessIn"'
        $response.Body | Should -Not -Match 'name="HogChoice"'
    }
    It 'persists and reloads every beef answer including bone choice and organs, and prints saved values' {
        $response=Invoke-BSCutSheetApi -Token $script:token -Method POST -Body (New-DonForm Beef)
        $response.StatusCode | Should -Be 303
        $saved=Invoke-DonFormSql 'SELECT * FROM DonBeefCutSheets WHERE OrderId=1;'
        $saved.CutFor | Should -Be 'Answer CutFor'
        $saved.RibSteakThicknessIn | Should -Be 1.5
        $saved.CircleChoice | Should -Be 'Beef Liver,Beef Heart'
        $definitions=& (Get-Module ButcherShop.CutSheets) {Get-BSDonCutSheetFields Beef}
        foreach($field in $definitions | Where-Object {$_.Name -notin @('CircleChoice','ArmEnglishRoastBoneChoice')}) {
            $saved.($field.Name) | Should -Not -BeNullOrEmpty
        }
        (Invoke-DonFormSql 'SELECT ArmEnglishRoastBoneChoice FROM BSDonBeefDetails;').ArmEnglishRoastBoneChoice | Should -Be BoneIn
        $loaded=Invoke-BSCutSheetApi -Token $script:token -Method GET
        $loaded.Body | Should -Match 'has been saved'
        $loaded.Body | Should -Match 'value="BoneIn" selected'
        $loaded.Body | Should -Match 'name="OrganLiver" value="1" checked'
        $printed=Invoke-BSCutSheetPrintApi -OrderId 1 -Roles ButcherShop
        $printed.StatusCode | Should -Be 200
        $printed.Body | Should -Match 'Bone-in'
        $printed.Body | Should -Match 'Beef Liver,Beef Heart'
    }
    It 'persists every hog answer, forces booked portion and preserves exact sausage format choices' {
        $script:token=(New-BSDonHogCutSheetLink -OrderId 2).Split('/')[-1]
        $response=Invoke-BSCutSheetApi -Token $script:token -Method POST -Body (New-DonForm Hog @{HogChoice='Whole';OrderId='1';SausageBulk='1';SausageRegularCased='0';SausageSmallLink='1'})
        $response.StatusCode | Should -Be 303
        $saved=Invoke-DonFormSql 'SELECT * FROM DonPorkCutSheets WHERE OrderId=2;'
        $saved.HogChoice | Should -Be Half
        $saved.PorkChopsPerPackage | Should -Be 2
        $saved.SausageBulk | Should -Be 1
        $saved.SausageRegularCased | Should -Be 0
        $saved.SausageSmallLink | Should -Be 1
        $definitions=& (Get-Module ButcherShop.CutSheets) {Get-BSDonCutSheetFields Hog}
        foreach($field in $definitions | Where-Object {$_.Name -notin @('SausageRegularCased','PutHamHocksIntoSausage')}) {
            $saved.($field.Name) | Should -Not -BeNullOrEmpty
        }
        (Invoke-BSCutSheetApi -Token $script:token -Method GET).Body | Should -Match 'name="SausageSmallLink"><option value="">Not specified</option><option value="0">No</option><option value="1" selected>Yes'
        (Invoke-BSCutSheetPrintApi -OrderId 2 -Roles ButcherShop).StatusCode | Should -Be 200
    }
    It 'updates all prior answers and clears optional cuts and organ selections' {
        Invoke-BSCutSheetApi -Token $script:token -Method POST -Body (New-DonForm Beef) | Out-Null
        $response=Invoke-BSCutSheetApi -Token $script:token -Method POST -Body (New-DonForm Beef @{RibSteakThicknessIn='';RibSteakPerPackage='';OrganLiver=$null;OrganHeart=$null;SpecialInstructions="O'Brien <script>safe</script>";ArmEnglishRoastBoneChoice=''})
        $response.StatusCode | Should -Be 303
        $saved=Invoke-DonFormSql 'SELECT * FROM DonBeefCutSheets;'
        $saved.RibSteakPerPackage | Should -BeNullOrEmpty
        $saved.CircleChoice | Should -BeNullOrEmpty
        $saved.SpecialInstructions | Should -Be "O'Brien <script>safe</script>"
        (Invoke-DonFormSql 'SELECT ArmEnglishRoastBoneChoice FROM BSDonBeefDetails;').ArmEnglishRoastBoneChoice | Should -BeNullOrEmpty
        (Invoke-BSCutSheetApi -Token $script:token -Method GET).Body | Should -Match '&lt;script&gt;safe&lt;/script&gt;'
    }
    It 'rejects invalid, contradictory and tampered form choices without saving and keeps safe entered values' {
        foreach($changes in @(@{RibSteakPerPackage='0'},@{RibSteakPerPackage='1.5'},@{RibSteakThicknessIn='-1'},@{RibRoastChoice='Invalid'},@{OrganNone='1'},@{OrganLiver='evil'},@{CutFor=''},@{csrf='wrong'})) {
            $response=Invoke-BSCutSheetApi -Token $script:token -Method POST -Body (New-DonForm Beef $changes)
            $response.StatusCode | Should -BeIn @(400,404)
        }
        (Invoke-DonFormSql 'SELECT count(*) AS Count FROM DonBeefCutSheets;').Count | Should -Be 0
        $response=Invoke-BSCutSheetApi -Token $script:token -Method POST -Body (New-DonForm Beef @{CutFor='<script>bad</script>';RibRoastChoice='invalid'})
        $response.Body | Should -Match '&lt;script&gt;bad&lt;/script&gt;'
        $response.Body | Should -Not -Match '<script>'
    }
    It 'rejects Don tokens after expiry, cancellation, shop or species reassignment' {
        foreach($change in @("Status='Cancelled'","SlotShop='McConnell'","Species='Hog'")) {
            Invoke-DonFormSql "UPDATE Orders SET Status='Confirmed',SlotShop='Don',Species='Beef' WHERE OrderId=1;"
            Invoke-DonFormSql "UPDATE Orders SET $change WHERE OrderId=1;"
            (Invoke-BSCutSheetApi -Token $script:token -Method GET).StatusCode | Should -Be 404
            (Invoke-BSCutSheetApi -Token $script:token -Method POST -Body (New-DonForm Beef)).StatusCode | Should -Be 404
        }
        Invoke-DonFormSql "UPDATE Orders SET Status='Confirmed',SlotShop='Don',Species='Beef'; UPDATE BSCutSheetLinks SET ExpiresAt=datetime('now','-1 day');"
        (Invoke-BSCutSheetApi -Token $script:token -Method GET).StatusCode | Should -Be 404
    }
    It 'preserves old McConnell links before and after the idempotent binding upgrade' {
        $mcToken=(New-BSBeefCutSheetLink -OrderId 3).Split('/')[-1]
        Invoke-DonFormSql 'DROP TABLE BSCutSheetLinkBindings;'
        (Invoke-BSCutSheetApi -Token $mcToken -Method GET).StatusCode | Should -Be 200
        New-BSDonHogCutSheetLink -OrderId 2 | Out-Null
        (Invoke-BSCutSheetApi -Token $mcToken -Method GET).StatusCode | Should -Be 200
        New-BSDonHogCutSheetLink -OrderId 2 | Out-Null
        (Invoke-DonFormSql 'SELECT count(*) AS Count FROM BSCutSheetLinks;').Count | Should -Be (Invoke-DonFormSql 'SELECT count(*) AS Count FROM BSCutSheetLinkBindings;').Count
    }
}
