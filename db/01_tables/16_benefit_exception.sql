-- BENEFIT_EXCEPTION: an authorised exception that allows a second benefit in one period (rule R2).
CREATE TABLE benefit_exception (
  exception_id  NUMBER GENERATED ALWAYS AS IDENTITY
                CONSTRAINT pk_benefit_exception PRIMARY KEY,
  household_id  NUMBER        NOT NULL CONSTRAINT fk_benefit_exc_household REFERENCES household,
  program_id    NUMBER        NOT NULL CONSTRAINT fk_benefit_exc_program REFERENCES government_program,
  period_year   NUMBER(4)     NOT NULL CONSTRAINT chk_benefit_exc_year CHECK (period_year BETWEEN 2000 AND 2100),
  reason        VARCHAR2(300) NOT NULL,
  approved_by   NUMBER        NOT NULL CONSTRAINT fk_benefit_exc_user REFERENCES system_user,
  approved_at   TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL
);
CREATE INDEX ix_benefit_exc_household ON benefit_exception (household_id);
CREATE INDEX ix_benefit_exc_program   ON benefit_exception (program_id);
CREATE INDEX ix_benefit_exc_user      ON benefit_exception (approved_by);
COMMENT ON TABLE benefit_exception IS 'Authorised exceptions to the one-benefit-per-period rule';
