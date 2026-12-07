-- GOVERNMENT_PROGRAM: support programmes and their budgets.
-- remaining_funds is reduced by trigger T4 when a scenario is approved.
CREATE TABLE government_program (
  program_id       NUMBER GENERATED ALWAYS AS IDENTITY
                   CONSTRAINT pk_government_program PRIMARY KEY,
  code             VARCHAR2(20)  NOT NULL CONSTRAINT uq_government_program_code UNIQUE,
  name             VARCHAR2(100) NOT NULL,
  eicv_module      VARCHAR2(10),
  fiscal_year      VARCHAR2(9)   DEFAULT '2026/27' NOT NULL,
  total_budget     NUMBER(16,2)  DEFAULT 0 NOT NULL CONSTRAINT chk_gov_program_budget CHECK (total_budget >= 0),
  remaining_funds  NUMBER(16,2)  DEFAULT 0 NOT NULL CONSTRAINT chk_gov_program_remaining CHECK (remaining_funds >= 0),
  status           VARCHAR2(8)   DEFAULT 'ACTIVE' NOT NULL
                   CONSTRAINT chk_gov_program_status CHECK (status IN ('ACTIVE','INACTIVE')),
  CONSTRAINT chk_gov_program_funds CHECK (remaining_funds <= total_budget)
);
COMMENT ON TABLE government_program IS 'Programmes (VUP, NSDS, Mutuelle subsidy, connections) and their budgets';
