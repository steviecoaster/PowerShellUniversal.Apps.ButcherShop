-- ==========================================
-- Minimal scheduling + cut-sheet schema
-- Beef & Hog only; Whole/Half/Quarter only
-- Recommended approach:
--   - Orders are linked to Customers
--   - CutSheets holds a few "default" (species-agnostic) cut settings
--   - CutItems holds per-cut specifics like "Pork Chops per package"
--   - DailySlots holds per-day capacity per species
-- ==========================================

PRAGMA foreign_keys = ON;

-- Wrap in a transaction so failures don't leave a partially-applied schema
BEGIN TRANSACTION;

-- =========================
-- Customers
-- =========================
CREATE TABLE IF NOT EXISTS Customers (
  CustomerId   INTEGER PRIMARY KEY AUTOINCREMENT,
  FirstName    TEXT NOT NULL,
  LastName     TEXT NOT NULL,
  Phone        TEXT,
  Email        TEXT,
  Notes        TEXT,
  CreatedAt    TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- =========================
-- Orders (one per animal/portion instance)
-- =========================
CREATE TABLE IF NOT EXISTS Orders (
  OrderId         INTEGER PRIMARY KEY AUTOINCREMENT,
  CustomerId      INTEGER NOT NULL,

  Species         TEXT NOT NULL CHECK (Species IN ('Beef','Hog')),
  Portion         TEXT NOT NULL CHECK (Portion IN ('Whole','Half','Quarter')),

  DropOffDate     TEXT NOT NULL,               -- YYYY-MM-DD
  SlotDate        TEXT,                        -- YYYY-MM-DD (the booked capacity day; define meaning in your workflow)
  EstimatedWeight REAL,                        -- optional (e.g., hanging weight estimate)

  Status          TEXT NOT NULL DEFAULT 'Received',
  DueDate         TEXT,                        -- YYYY-MM-DD optional

  CreatedAt       TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UpdatedAt       TEXT,

  FOREIGN KEY (CustomerId) REFERENCES Customers(CustomerId) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_orders_customer ON Orders(CustomerId);
CREATE INDEX IF NOT EXISTS idx_orders_dropoff  ON Orders(DropOffDate);
CREATE INDEX IF NOT EXISTS idx_orders_slotdate ON Orders(SlotDate);
CREATE INDEX IF NOT EXISTS idx_orders_status   ON Orders(Status);

-- =========================
-- CutSheets (one per order; default/generic settings)
-- Use these as "defaults" for the order. For per-cut rules (e.g. Pork Chops per package),
-- store them in CutItems.
-- =========================
CREATE TABLE IF NOT EXISTS CutSheets (
  CutSheetId               INTEGER PRIMARY KEY AUTOINCREMENT,
  OrderId                  INTEGER NOT NULL UNIQUE,

  PackagingType            TEXT,     -- Wrap | Vacuum (optionally enforce later)
  LabelName                TEXT,
  SpecialInstructions      TEXT,

  -- Default "primary cut" rule:
  -- Beef UI can label as "Steaks per package"
  -- Hog UI can label as "Chops per package"
  PrimaryCutThicknessInches REAL,    -- e.g., 1.0 (optional)
  PrimaryCutsPerPackage     INTEGER, -- e.g., 2 (optional)
  PrimaryCutNotes           TEXT,    -- e.g., "Ribeye 2/pkg, Sirloin 1/pkg"

  -- Roasts / grind (generic)
  RoastSizeLbs             REAL,     -- e.g., 3.5
  GrindPackageSizeLbs      REAL,     -- e.g., 1.0
  GrindPreference          TEXT,     -- e.g., "Mostly ground" / "More roasts"
  GrindNotes               TEXT,     -- e.g., beef "80/20", hog "add fat", etc.

  CreatedAt                TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,

  FOREIGN KEY (OrderId) REFERENCES Orders(OrderId) ON DELETE CASCADE,

  CHECK (PrimaryCutsPerPackage IS NULL OR PrimaryCutsPerPackage >= 1),
  CHECK (PrimaryCutThicknessInches IS NULL OR PrimaryCutThicknessInches > 0),
  CHECK (RoastSizeLbs IS NULL OR RoastSizeLbs > 0),
  CHECK (GrindPackageSizeLbs IS NULL OR GrindPackageSizeLbs > 0)
);

CREATE INDEX IF NOT EXISTS idx_cutsheets_order ON CutSheets(OrderId);

-- =========================
-- CutItems (optional but recommended for accuracy)
-- Store per-cut details like:
--   - Pork Chops per package
--   - Ribeye per package
--   - Steak thickness by cut
--   - Bacon packing notes, etc.
-- =========================
CREATE TABLE IF NOT EXISTS CutItems (
  CutItemId        INTEGER PRIMARY KEY AUTOINCREMENT,
  OrderId          INTEGER NOT NULL,

  CutName          TEXT NOT NULL,      -- 'Pork Chops', 'Ribeye', 'Shoulder Roast', etc.
  ThicknessInches  REAL,               -- optional
  PerPackage       INTEGER,            -- e.g., 2 chops per package
  Notes            TEXT,

  FOREIGN KEY (OrderId) REFERENCES Orders(OrderId) ON DELETE CASCADE,

  CHECK (PerPackage IS NULL OR PerPackage >= 1),
  CHECK (ThicknessInches IS NULL OR ThicknessInches > 0)
);

CREATE INDEX IF NOT EXISTS idx_cutitems_order ON CutItems(OrderId);
CREATE INDEX IF NOT EXISTS idx_cutitems_cutname ON CutItems(CutName);

-- =========================
-- Daily capacity slots (per species per day)
-- Example: 2025-12-20 Beef TotalSlots=3 means you can take 3 beef that day.
-- Reserve by incrementing ReservedSlots when an order is booked onto that SlotDate.
-- =========================
CREATE TABLE IF NOT EXISTS DailySlots (
  SlotDate        TEXT NOT NULL,  -- YYYY-MM-DD
  Species         TEXT NOT NULL CHECK (Species IN ('Beef','Hog')),

  -- Shop name or code. Examples: "Don's Meats", "McConnell".
  -- NOTE: Older DBs may not have this column; use the migration script under src/tools.
  Shop            TEXT NOT NULL DEFAULT 'Default',

  TotalSlots      INTEGER NOT NULL CHECK (TotalSlots >= 0),
  ReservedSlots   INTEGER NOT NULL DEFAULT 0 CHECK (ReservedSlots >= 0),

  PRIMARY KEY (SlotDate, Species, Shop),
  CHECK (ReservedSlots <= TotalSlots)
);

CREATE INDEX IF NOT EXISTS idx_dailyslots_date ON DailySlots(SlotDate);
CREATE INDEX IF NOT EXISTS idx_dailyslots_shop ON DailySlots(Shop);
CREATE INDEX IF NOT EXISTS idx_dailyslots_species ON DailySlots(Species);

-- =========================
-- AvailabilityEvents
-- An audit/event log for availability changes over time.
-- This lets you add entries like:
--   Shop=Don's Meats, Species=Beef, SlotDate=2026-02-01, Delta=+2
-- and keep a record of *why* capacity changed.
--
-- The current availability surface is still DailySlots (materialized totals).
-- Events are written for history/audit, and the DailySlots row is upserted.
-- =========================
CREATE TABLE IF NOT EXISTS AvailabilityEvents (
  AvailabilityEventId INTEGER PRIMARY KEY AUTOINCREMENT,

  SlotDate            TEXT NOT NULL, -- YYYY-MM-DD
  Species             TEXT NOT NULL CHECK (Species IN ('Beef','Hog')),
  Shop                TEXT NOT NULL,

  -- How this event should apply to TotalSlots.
  --   Add: TotalSlots = TotalSlots + SlotCount
  --   Set: TotalSlots = SlotCount
  Mode                TEXT NOT NULL CHECK (Mode IN ('Add','Set')),
  SlotCount           INTEGER NOT NULL CHECK (SlotCount >= 0),

  Note                TEXT,

  CreatedAt           TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_availabilityevents_date ON AvailabilityEvents(SlotDate);
CREATE INDEX IF NOT EXISTS idx_availabilityevents_shop ON AvailabilityEvents(Shop);
CREATE INDEX IF NOT EXISTS idx_availabilityevents_species ON AvailabilityEvents(Species);

-- =========================
-- (Optional) Helpful view: availability by day/species
-- =========================
CREATE VIEW IF NOT EXISTS v_DailyAvailability AS
SELECT
  SlotDate,
  Species,
  Shop,
  TotalSlots,
  ReservedSlots,
  (TotalSlots - ReservedSlots) AS AvailableSlots
FROM DailySlots;

COMMIT;
