-- SCENARIO_PARAMETER (support): every limit and setting the rules use, in ONE place.
-- scenario_id NULL = the default value for all scenarios. Change a value here to change a rule live.
CREATE TABLE scenario_parameter (
  parameter_id  NUMBER GENERATED ALWAYS AS IDENTITY
                CONSTRAINT pk_scenario_parameter PRIMARY KEY,
  scenario_id   NUMBER        CONSTRAINT fk_scenario_param_scenario REFERENCES policy_scenario,
  param_name    VARCHAR2(40)  NOT NULL,
  param_value   NUMBER        NOT NULL,
  unit          VARCHAR2(20),
  source_note   VARCHAR2(200) NOT NULL,
  is_assumption CHAR(1)       DEFAULT 'Y' NOT NULL
                CONSTRAINT chk_scenario_param_assump CHECK (is_assumption IN ('Y','N')),
  CONSTRAINT uq_scenario_parameter UNIQUE (scenario_id, param_name)
);
CREATE INDEX ix_scenario_param_name ON scenario_parameter (param_name);
COMMENT ON TABLE scenario_parameter IS 'Thresholds, tiers and costs used by the rules (one named place)';
