function Get-BSDonCutSheetSections {
    param([ValidateSet('Beef','Hog')][string]$Species)
    if ($Species -eq 'Beef') {
        [ordered]@{
            'Customer' = @(
                'CutFor|Cut for', 'Phone|Phone', 'BeefFrom|Beef from', 'CircleChoice|Beef liver / heart / tongue selections'
            )
            'Rib and shoulder cuts' = @(
                'RibSteakThicknessIn|Rib steak thickness (in)', 'RibSteakPerPackage|Rib steaks per package',
                'RibEyeThicknessIn|Rib-eye thickness (in)', 'RibEyePerPackage|Rib-eyes per package',
                'RibRoastChoice|Rib roast', 'RibRoastLbsPerRoast|Rib roast (lb each)',
                'ChuckRoastLbsPerRoast|Chuck roast (lb each)', 'ArmEnglishRoastLbsPerRoast|Arm / English roast (lb each)',
                'ArmEnglishRoastBoneChoice|Arm / English roast bone',
                'BeefShortRibsChoice|Short ribs', 'BeefShortRibsLbsPerPackage|Short ribs (lb per package)',
                'BeefShortRibsPackagesWanted|Short rib packages wanted'
            )
            'Loin and round cuts' = @(
                'TBoneThicknessIn|T-bone thickness (in)', 'TBonePerPackage|T-bones per package',
                'PorterhouseThicknessIn|Porterhouse thickness (in)', 'PorterhousePerPackage|Porterhouse per package',
                'SirloinThicknessIn|Sirloin thickness (in)', 'SirloinPerPackage|Sirloin per package',
                'RoundTipChoice|Round tip', 'RoundTipRoastLbsEach|Round tip roast (lb each)',
                'RoundTipSteakThicknessIn|Round tip steak thickness (in)', 'RoundTipSteakPerPackage|Round tip steaks per package',
                'RoundSteakChoice|Round steak', 'RoundSteakThicknessIn|Round steak thickness (in)',
                'PlainRoundSteakWholePerPackage|Whole plain round steaks per package',
                'PlainRoundSteakHalfPerPackage|Half plain round steaks per package',
                'CubedSteakServingSizePerPackage|Cubed steak servings per package',
                'TopRoundLbsPerRoast|Top round roast (lb each)', 'BottomRoundLbsPerRoast|Bottom round roast (lb each)',
                'EyeOfRoundLbsPerRoast|Eye of round roast (lb each)', 'RumpRoastChoice|Rump roast',
                'RumpRoastLbsPerRoast|Rump roast (lb each)', 'PotRoastChoice|Pot roast', 'PotRoastLbsPerRoast|Pot roast (lb each)'
            )
            'Trim, ground beef and extras' = @(
                'StewMeatChoice|Stew meat', 'StewMeatLbsPerPackage|Stew meat (lb per package)', 'StewMeatTotalPackages|Stew meat packages',
                'SoupBoilingBonesChoice|Soup / boiling bones', 'SoupBoilingBonesTotalPackages|Soup / boiling bone packages',
                'PlateBoilChoice|Plate boil', 'PlateBoilTotalPackages|Plate boil packages',
                'ShankCrossCutChoice|Cross-cut shank', 'ShankCrossCutTotalPackages|Cross-cut shank packages',
                'GroundBeefLbsPerPackage|Ground beef (lb per package)', 'PattiesPerPackage|Patties per package',
                'HowMuchMadeInPattiesLbs|Total made into patties (lb)'
            )
        }
    }
    else {
        [ordered]@{
            'Customer' = @('CutFor|Cut for', 'Phone|Phone', 'PorkFrom|Pork from', 'HogChoice|Saved sheet portion')
            'Chops, loin, shoulder and ribs' = @(
                'PorkChopsThicknessIn|Chop thickness (in)', 'PorkChopsPerPackage|Chops per package',
                'PorkLoinRoastLbsPerRoast|Loin roast (lb each)', 'ShoulderChoice|Shoulder',
                'ShoulderRoastsLbsPerRoast|Shoulder roast (lb each)', 'ShoulderSteaksThicknessIn|Shoulder steak thickness (in)',
                'ShoulderSteaksPerPackage|Shoulder steaks per package', 'PicnicHamWholeHalfSliced|Picnic ham',
                'SpareRibsChoice|Spare ribs', 'SpareRibsLbsPerCut|Spare ribs (lb per cut)',
                'SpareRibsPiecesPerPackage|Spare rib pieces per package', 'SpareRibsWholeSlabPerPackage|Whole slabs per package'
            )
            'Hams, fresh leg, bacon and hocks' = @(
                'HamChoice|Ham', 'CuredHamPortion|Cured ham portion', 'CuredHamSliceStyle|Cured ham slicing',
                'CuredHamSlicesPerPackage|Cured ham slices per package', 'FreshLegPortion|Fresh leg portion',
                'FreshLegCutIntoRoastsLbs|Fresh leg roast (lb each)', 'FreshLegProcessStyle|Fresh leg processing',
                'FreshLegSlicesOrSteaksPerPackage|Fresh leg slices / steaks per package', 'BaconChoice|Bacon',
                'BaconLbsPerPackage|Bacon (lb per package)', 'BaconSliceThickness|Bacon thickness',
                'HamHocksChoice|Ham hocks', 'PutHamHocksIntoSausage|Put ham hocks into sausage'
            )
            'Sausage and organs' = @(
                'SausageSeasoning|Sausage seasoning', 'SausageBulk|Bulk sausage', 'SausageBulkLbsPerPackage|Bulk sausage (lb per package)',
                'SausageRegularCased|Regular cased sausage', 'SausageRegularCasedLbsPerPackage|Regular cased sausage (lb per package)',
                'SausageSmallLink|Small links', 'SausageSmallLinkLbsPerPackage|Small links (lb per package)',
                'SausageNotes|Sausage notes', 'LiverChoice|Liver', 'HeartChoice|Heart', 'TongueChoice|Tongue'
            )
        }
    }
}
