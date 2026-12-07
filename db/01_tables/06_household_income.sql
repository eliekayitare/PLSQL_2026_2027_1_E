-- HOUSEHOLD_INCOME: money received by a household (EICV7 S9B transfers in).
CREATE TABLE household_income (
  income_id        NUMBER GENERATED ALWAYS AS IDENTITY
                   CONSTRAINT pk_household_income PRIMARY KEY,
  household_id     NUMBER        NOT NULL CONSTRAINT fk_household_income_household REFERENCES household,
  source_type      VARCHAR2(20)  NOT NULL
                   CONSTRAINT chk_household_income_type CHECK (source_type IN ('TRANSFER_IN','OTHER_INCOME')),
  amount_rwf       NUMBER(14,2)  NOT NULL CONSTRAINT chk_household_income_amt CHECK (amount_rwf >= 0),
  reference_months NUMBER(2)     DEFAULT 12 NOT NULL
                   CONSTRAINT chk_household_income_months CHECK (reference_months BETWEEN 1 AND 12)
);
CREATE INDEX ix_household_income_household ON household_income (household_id);
COMMENT ON TABLE household_income IS 'Income and transfers received (amounts in RWF)';
