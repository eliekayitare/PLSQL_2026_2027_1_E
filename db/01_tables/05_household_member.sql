-- HOUSEHOLD_MEMBER: one row per person (EICV7 person file).
CREATE TABLE household_member (
  member_id            NUMBER GENERATED ALWAYS AS IDENTITY
                       CONSTRAINT pk_household_member PRIMARY KEY,
  household_id         NUMBER       NOT NULL CONSTRAINT fk_household_member_household REFERENCES household,
  eicv_pid             NUMBER(3)    NOT NULL,
  sex                  CHAR(1)      NOT NULL CONSTRAINT chk_household_member_sex CHECK (sex IN ('M','F')),
  age                  NUMBER(3)    CONSTRAINT chk_household_member_age CHECK (age BETWEEN 0 AND 120),
  relation_to_head     NUMBER(2),
  has_health_insurance CHAR(1)      CONSTRAINT chk_household_member_ins CHECK (has_health_insurance IN ('Y','N')),
  has_disability       CHAR(1)      CONSTRAINT chk_household_member_dis CHECK (has_disability IN ('Y','N')),
  attends_school       CHAR(1)      CONSTRAINT chk_household_member_sch CHECK (attends_school IN ('Y','N')),
  CONSTRAINT uq_household_member UNIQUE (household_id, eicv_pid)
);
COMMENT ON TABLE household_member IS 'Persons of each household (EICV7 person file)';
