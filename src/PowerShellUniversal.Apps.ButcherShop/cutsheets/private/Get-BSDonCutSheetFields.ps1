function Get-BSDonCutSheetFields {
    param([ValidateSet('Beef','Hog')][string]$Species)
    $choices = @{
        RibRoastChoice=@('Yes','No'); BeefShortRibsChoice=@('None','Some'); RoundTipChoice=@('Roast','Steaks','Both','None')
        RoundSteakChoice=@('AllPlain','HalfPlainHalfCubed','AllCubed'); RumpRoastChoice=@('Yes','None'); PotRoastChoice=@('Yes','None')
        StewMeatChoice=@('No','Yes'); SoupBoilingBonesChoice=@('No','Yes'); PlateBoilChoice=@('No','Yes'); ShankCrossCutChoice=@('No','Yes')
        ArmEnglishRoastBoneChoice=@('BoneIn','Boneless')
        ShoulderChoice=@('Roasts','Steaks','PicnicHam','None'); PicnicHamWholeHalfSliced=@('Whole','Half','Sliced')
        SpareRibsChoice=@('Cut','WholeSlab'); HamChoice=@('CuredSmoked','FreshLeg','None')
        CuredHamPortion=@('Whole','Half','Quartered'); CuredHamSliceStyle=@('CenterSlices','AllSliced','None')
        FreshLegPortion=@('Whole','Half','Quartered'); FreshLegProcessStyle=@('CenterSlices','AllSliced','CubedPorkSteaks','None')
        BaconChoice=@('CuredSmoked','FreshSide','None'); BaconSliceThickness=@('Thick','Medium','Thin')
        HamHocksChoice=@('CuredSmoked','FreshHocks','None'); SausageSeasoning=@('Plain','SaltPepper','CountryMild','SageHot','SweetItalian','HotItalian','None')
        LiverChoice=@('YesSliced','No','Yes'); HeartChoice=@('Yes','No'); TongueChoice=@('Yes','No')
        PutHamHocksIntoSausage=@('0','1'); SausageBulk=@('0','1'); SausageRegularCased=@('0','1'); SausageSmallLink=@('0','1')
    }
    $positiveCounts = @('RibSteakPerPackage','RibEyePerPackage','TBonePerPackage','PorterhousePerPackage','SirloinPerPackage',
        'RoundTipSteakPerPackage','PattiesPerPackage','PorkChopsPerPackage','ShoulderSteaksPerPackage',
        'SpareRibsPiecesPerPackage','CuredHamSlicesPerPackage','FreshLegSlicesOrSteaksPerPackage')
    $sections = Get-BSDonCutSheetSections -Species $Species
    foreach ($section in $sections.GetEnumerator()) {
        foreach ($definition in $section.Value) {
            $field,$label = $definition.Split('|',2)
            if ($field -eq 'HogChoice') { continue }
            $type = if ($choices.ContainsKey($field)) { 'Choice' }
                elseif ($field -match 'PerPackage$|PackagesWanted$|TotalPackages$') { 'Integer' }
                elseif ($field -match 'ThicknessIn$|Lbs') { 'Decimal' }
                else { 'Text' }
            [pscustomobject]@{Name=$field;Label=$label;Section=$section.Key;Type=$type;Choices=$choices[$field];Minimum=[int]($field -in $positiveCounts)}
        }
    }
    [pscustomobject]@{Name='SpecialInstructions';Label='Special instructions';Section='Special instructions';Type='Text';Choices=$null;Minimum=0}
}
