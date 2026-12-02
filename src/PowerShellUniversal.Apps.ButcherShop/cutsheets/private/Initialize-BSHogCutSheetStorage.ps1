function Initialize-BSHogCutSheetStorage {
    $null = Invoke-BSSchedulingQuery -Query @'
CREATE TABLE IF NOT EXISTS McConnellHogCutSheets (
 OrderId INTEGER PRIMARY KEY REFERENCES Orders(OrderId) ON DELETE CASCADE,
 CustomerName TEXT,Phone TEXT,HogPortion TEXT NOT NULL CHECK(HogPortion IN ('Whole','Half')),HangingWeight REAL,
 PorkChopsPerPackage INTEGER,ChopThickness TEXT,ChopStyle TEXT CHECK(ChopStyle IN ('Fresh','CuredSmoked')),
 LoinRoastSizeLbs REAL,NoLoinRoast INTEGER DEFAULT 0,
 BaconStyle TEXT CHECK(BaconStyle IN ('CuredSmoked','FreshSide')),CountryStyleRibs INTEGER DEFAULT 0,
 SpareRibsStyle TEXT CHECK(SpareRibsStyle IN ('Slab','Quartered')),HamStyle TEXT CHECK(HamStyle IN ('CuredSmoked','Fresh')),
 HamSizeLbs REAL,HamSliced INTEGER DEFAULT 0,HamWhole INTEGER DEFAULT 0,HamHalved INTEGER DEFAULT 0,
 ShoulderRoastSizeLbs REAL,ShoulderSlicesPerPackage INTEGER,NoShoulder INTEGER DEFAULT 0,
 GroundPork INTEGER DEFAULT 0,SausageRegular INTEGER DEFAULT 0,SausageSweetItalian INTEGER DEFAULT 0,
 SausageHotItalian INTEGER DEFAULT 0,SausageBulk INTEGER DEFAULT 0,SausageBigLinks INTEGER DEFAULT 0,
 SausageSmallLinks INTEGER DEFAULT 0,SausageQuarterLbPatties INTEGER DEFAULT 0,
 SpecialInstructions TEXT,CreatedAt TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE IF NOT EXISTS BSMcConnellHogDetails (
 OrderId INTEGER PRIMARY KEY REFERENCES Orders(OrderId) ON DELETE CASCADE,
 FairNumber TEXT,Source TEXT,SausageChoices TEXT NOT NULL,UpdatedAt TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
'@
}
