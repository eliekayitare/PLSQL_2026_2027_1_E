-- POLICY_SCENARIO: one budget option. DRAFT -> SUBMITTED -> APPROVED (or REJECTED).
-- An approved scenario is locked (trigger T2, rule R6); a change creates a new version (parent_id).
CREATE TABLE policy_scenario (
  scenario_id      NUMBER GENERATED ALWAYS AS IDENTITY
                   CONSTRAINT pk_policy_scenario PRIMARY KEY,
  program_id       NUMBER        NOT NULL CONSTRAINT fk_policy_scenario_program REFERENCES government_program,
  name             VARCHAR2(80)  NOT NULL,
  version_no       NUMBER(3)     DEFAULT 1 NOT NULL CONSTRAINT chk_policy_scenario_version CHECK (version_no >= 1),
  parent_id        NUMBER        CONSTRAINT fk_policy_scenario_parent REFERENCES policy_scenario,
  status           VARCHAR2(10)  DEFAULT 'DRAFT' NOT NULL
                   CONSTRAINT chk_policy_scenario_status CHECK (status IN ('DRAFT','SUBMITTED','APPROVED','REJECTED')),
  total_budget     NUMBER(16,2)  NOT NULL CONSTRAINT chk_policy_scenario_budget CHECK (total_budget > 0),
  share_health     NUMBER(5,4)   NOT NULL CONSTRAINT chk_policy_scenario_sh CHECK (share_health BETWEEN 0 AND 1),
  share_education  NUMBER(5,4)   NOT NULL CONSTRAINT chk_policy_scenario_se CHECK (share_education BETWEEN 0 AND 1),
  share_water      NUMBER(5,4)   NOT NULL CONSTRAINT chk_policy_scenario_sw CHECK (share_water BETWEEN 0 AND 1),
  weight_poor      NUMBER(5,4)   NOT NULL CONSTRAINT chk_policy_scenario_wp CHECK (weight_poor BETWEEN 0 AND 1),
  weight_health    NUMBER(5,4)   NOT NULL CONSTRAINT chk_policy_scenario_wh CHECK (weight_health BETWEEN 0 AND 1),
  weight_water     NUMBER(5,4)   NOT NULL CONSTRAINT chk_policy_scenario_ww CHECK (weight_water BETWEEN 0 AND 1),
  created_by       NUMBER        NOT NULL CONSTRAINT fk_policy_scenario_creator REFERENCES system_user,
  created_at       TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
  approved_by      NUMBER        CONSTRAINT fk_policy_scenario_approver REFERENCES system_user,
  approved_at      TIMESTAMP,
  -- the three service shares, and the three need weights, must each add up to 1
  CONSTRAINT chk_policy_scenario_shares  CHECK (share_health + share_education + share_water = 1),
  CONSTRAINT chk_policy_scenario_weights CHECK (weight_poor + weight_health + weight_water = 1),
  -- four-eyes: nobody approves their own scenario
  CONSTRAINT chk_policy_scenario_4eyes   CHECK (approved_by IS NULL OR approved_by <> created_by),
  CONSTRAINT chk_policy_scenario_approved CHECK
    (status <> 'APPROVED' OR (approved_by IS NOT NULL AND approved_at IS NOT NULL)),
  CONSTRAINT uq_policy_scenario UNIQUE (name, version_no)
);
CREATE INDEX ix_policy_scenario_program  ON policy_scenario (program_id);
CREATE INDEX ix_policy_scenario_parent   ON policy_scenario (parent_id);
CREATE INDEX ix_policy_scenario_creator  ON policy_scenario (created_by);
CREATE INDEX ix_policy_scenario_approver ON policy_scenario (approved_by);
COMMENT ON TABLE policy_scenario IS 'Versioned budget scenarios with an approval workflow';
