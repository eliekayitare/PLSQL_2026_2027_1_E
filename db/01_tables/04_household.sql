-- HOUSEHOLD: one row per EICV7 household (poverty file + household file).
-- weight = number of real households this sampled household represents.
CREATE TABLE household (
  household_id     NUMBER GENERATED ALWAYS AS IDENTITY
                   CONSTRAINT pk_household PRIMARY KEY,
  eicv_hhid        VARCHAR2(20)  NOT NULL CONSTRAINT uq_household_hhid UNIQUE,
  location_id      NUMBER        NOT NULL CONSTRAINT fk_household_location REFERENCES location,
  urban_rural      VARCHAR2(5)   NOT NULL
                   CONSTRAINT chk_household_ur CHECK (urban_rural IN ('URBAN','RURAL')),
  weight           NUMBER(12,4)  NOT NULL CONSTRAINT chk_household_weight CHECK (weight > 0),
  hh_size          NUMBER(3)     NOT NULL CONSTRAINT chk_household_size CHECK (hh_size BETWEEN 1 AND 30),
  adult_equiv      NUMBER(6,3)   CONSTRAINT chk_household_ae CHECK (adult_equiv > 0),
  consumption      NUMBER(14,2)  CONSTRAINT chk_household_cons CHECK (consumption > 0),
  consumption_ae   NUMBER(14,2)  CONSTRAINT chk_household_cons_ae CHECK (consumption_ae > 0),
  -- real consumption per adult equivalent (Jan 2024 prices): what NISR compares with the poverty lines
  real_cons_ae     NUMBER(14,2)  CONSTRAINT chk_household_real_cons CHECK (real_cons_ae > 0),
  quintile         NUMBER(1)     CONSTRAINT chk_household_quintile CHECK (quintile BETWEEN 1 AND 5),
  poverty_status   VARCHAR2(12)  CONSTRAINT chk_household_poverty CHECK
                     (poverty_status IN ('EXTREME_POOR','POOR','NON_POOR')),
  water_source     NUMBER(3),
  water_minutes    NUMBER(5)     CONSTRAINT chk_household_water_min CHECK (water_minutes >= 0),
  grid_electricity CHAR(1)       CONSTRAINT chk_household_grid CHECK (grid_electricity IN ('Y','N')),
  has_internet     CHAR(1)       CONSTRAINT chk_household_internet CHECK (has_internet IN ('Y','N')),
  toilet_type      NUMBER(3),
  is_outlier       CHAR(1)       DEFAULT 'N' NOT NULL
                   CONSTRAINT chk_household_outlier CHECK (is_outlier IN ('Y','N')),
  created_at       TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL
);
CREATE INDEX ix_household_location ON household (location_id);
COMMENT ON TABLE household IS 'EICV7 households; every count is SUM(weight)';
