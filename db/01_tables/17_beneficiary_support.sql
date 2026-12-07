-- BENEFICIARY_SUPPORT: support a household received from a programme (EICV7 S9D1-S9D5).
-- Rule R2: the unique key allows only one row per household, programme and year,
-- unless the extra row points to an authorised BENEFIT_EXCEPTION.
-- (Oracle treats two rows with the same values and exception_id NULL as duplicates.)
CREATE TABLE beneficiary_support (
  support_id    NUMBER GENERATED ALWAYS AS IDENTITY
                CONSTRAINT pk_beneficiary_support PRIMARY KEY,
  household_id  NUMBER        NOT NULL CONSTRAINT fk_beneficiary_household REFERENCES household,
  program_id    NUMBER        NOT NULL CONSTRAINT fk_beneficiary_program REFERENCES government_program,
  period_year   NUMBER(4)     NOT NULL CONSTRAINT chk_beneficiary_year CHECK (period_year BETWEEN 2000 AND 2100),
  amount_rwf    NUMBER(14,2)  CONSTRAINT chk_beneficiary_amt CHECK (amount_rwf >= 0),
  exception_id  NUMBER        CONSTRAINT fk_beneficiary_exception REFERENCES benefit_exception,
  CONSTRAINT uq_beneficiary_support UNIQUE (household_id, program_id, period_year, exception_id)
);
CREATE INDEX ix_beneficiary_program   ON beneficiary_support (program_id);
CREATE INDEX ix_beneficiary_exception ON beneficiary_support (exception_id);
COMMENT ON TABLE beneficiary_support IS 'Programme support received by households';
