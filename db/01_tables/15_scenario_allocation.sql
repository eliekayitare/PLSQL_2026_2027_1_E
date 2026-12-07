-- SCENARIO_ALLOCATION: the amount one scenario gives one district for one budget line.
-- Total per scenario must not exceed the scenario budget (trigger T1, rule R3).
CREATE TABLE scenario_allocation (
  allocation_id  NUMBER GENERATED ALWAYS AS IDENTITY
                 CONSTRAINT pk_scenario_allocation PRIMARY KEY,
  scenario_id    NUMBER        NOT NULL CONSTRAINT fk_scenario_alloc_scenario REFERENCES policy_scenario,
  location_id    NUMBER        NOT NULL CONSTRAINT fk_scenario_alloc_location REFERENCES location,
  service_group  VARCHAR2(10)  NOT NULL
                 CONSTRAINT chk_scenario_alloc_group CHECK (service_group IN ('HEALTH','EDUCATION','WATER')),
  need_share     NUMBER(9,8)   NOT NULL CONSTRAINT chk_scenario_alloc_share CHECK (need_share BETWEEN 0 AND 1),
  amount_rwf     NUMBER(16,2)  NOT NULL CONSTRAINT chk_scenario_alloc_amt CHECK (amount_rwf >= 0),
  CONSTRAINT uq_scenario_allocation UNIQUE (scenario_id, location_id, service_group)
);
CREATE INDEX ix_scenario_alloc_location ON scenario_allocation (location_id);
COMMENT ON TABLE scenario_allocation IS 'District amounts per scenario and budget line';
