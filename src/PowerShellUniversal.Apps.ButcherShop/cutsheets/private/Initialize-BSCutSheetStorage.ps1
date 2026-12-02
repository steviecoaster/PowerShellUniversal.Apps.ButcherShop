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
