-- PROGRAM_ELIGIBILITY_RULE: who a programme targets, kept as data so it can change without code.
CREATE TABLE program_eligibility_rule (
  rule_id      NUMBER GENERATED ALWAYS AS IDENTITY
               CONSTRAINT pk_program_eligibility_rule PRIMARY KEY,
  program_id   NUMBER        NOT NULL CONSTRAINT fk_eligibility_rule_program REFERENCES government_program,
  rule_type    VARCHAR2(20)  NOT NULL
               CONSTRAINT chk_eligibility_rule_type CHECK (rule_type IN
                 ('MAX_QUINTILE','POVERTY_STATUS','MIN_HH_SIZE','HAS_DISABILITY')),
  rule_value   VARCHAR2(30)  NOT NULL,
  is_active    CHAR(1)       DEFAULT 'Y' NOT NULL
               CONSTRAINT chk_eligibility_rule_active CHECK (is_active IN ('Y','N')),
  CONSTRAINT uq_eligibility_rule UNIQUE (program_id, rule_type)
);
COMMENT ON TABLE program_eligibility_rule IS 'Targeting rules per programme';
