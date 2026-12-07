-- HOUSEHOLD_ASSET: savings and accounts held by members (EICV7 S10C).
CREATE TABLE household_asset (
  asset_id       NUMBER GENERATED ALWAYS AS IDENTITY
                 CONSTRAINT pk_household_asset PRIMARY KEY,
  household_id   NUMBER        NOT NULL CONSTRAINT fk_household_asset_household REFERENCES household,
  eicv_pid       NUMBER(3),
  asset_type     VARCHAR2(20)  NOT NULL
                 CONSTRAINT chk_household_asset_type CHECK (asset_type IN
                   ('BANK_ACCOUNT','MOBILE_MONEY','SACCO','TONTINE','OTHER')),
  earns_interest CHAR(1)       CONSTRAINT chk_household_asset_int CHECK (earns_interest IN ('Y','N'))
);
CREATE INDEX ix_household_asset_household ON household_asset (household_id);
COMMENT ON TABLE household_asset IS 'Financial assets of household members';
