function Initialize-BSHogCutSheetDefinitions {
    $script:HogSausageFields = @('RegularBulk','RegularBigLinks','RegularSmallLinks','RegularPatties',
        'SweetItalianBulk','SweetItalianBigLinks','HotItalianBulk','HotItalianBigLinks')
    $script:HogColumns = @('CustomerName','Phone','HangingWeight','PorkChopsPerPackage','ChopThickness','ChopStyle',
        'LoinRoastSizeLbs','NoLoinRoast','BaconStyle','CountryStyleRibs','SpareRibsStyle','HamStyle','HamSizeLbs',
        'HamSliced','HamWhole','HamHalved','ShoulderRoastSizeLbs','ShoulderSlicesPerPackage','NoShoulder',
        'GroundPork','SausageRegular','SausageSweetItalian','SausageHotItalian','SausageBulk','SausageBigLinks',
        'SausageSmallLinks','SausageQuarterLbPatties','SpecialInstructions')
}
