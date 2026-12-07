-- HOUSEHOLD_EXPENDITURE: spending items (EICV7 S9C other expenditure).
CREATE TABLE household_expenditure (
  expenditure_id   NUMBER GENERATED ALWAYS AS IDENTITY
                   CONSTRAINT pk_household_expenditure PRIMARY KEY,
  household_id     NUMBER        NOT NULL CONSTRAINT fk_household_exp_household REFERENCES household,
  item_code        NUMBER(5)     NOT NULL,
  category         VARCHAR2(15)  NOT NULL
                   CONSTRAINT chk_household_exp_cat CHECK (category IN
                     ('HEALTH','EDUCATION','HOUSING','TRANSPORT','SOCIAL','OTHER')),
  amount_rwf       NUMBER(14,2)  NOT NULL CONSTRAINT chk_household_exp_amt CHECK (amount_rwf >= 0),
  reference_months NUMBER(2)     DEFAULT 12 NOT NULL
                   CONSTRAINT chk_household_exp_months CHECK (reference_months BETWEEN 1 AND 12)
);
CREATE INDEX ix_household_exp_household ON household_expenditure (household_id);
COMMENT ON TABLE household_expenditure IS 'Household spending by item (amounts in RWF)';
