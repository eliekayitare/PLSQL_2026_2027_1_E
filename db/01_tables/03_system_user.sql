-- SYSTEM_USER: people who use UHIS. Role and status are checked in PL/SQL on every action.
CREATE TABLE system_user (
  user_id        NUMBER GENERATED ALWAYS AS IDENTITY
                 CONSTRAINT pk_system_user PRIMARY KEY,
  username       VARCHAR2(30)  NOT NULL CONSTRAINT uq_system_user_username UNIQUE,
  password_hash  VARCHAR2(128) NOT NULL,
  full_name      VARCHAR2(100) NOT NULL,
  role           VARCHAR2(20)  NOT NULL
                 CONSTRAINT chk_system_user_role CHECK (role IN
                   ('ANALYST','DISTRICT_OFFICER','BUDGET_OFFICER','ADMIN','AUDITOR')),
  status         VARCHAR2(8)   DEFAULT 'ACTIVE' NOT NULL
                 CONSTRAINT chk_system_user_status CHECK (status IN ('ACTIVE','INACTIVE')),
  district_id    NUMBER        CONSTRAINT fk_system_user_location REFERENCES location,
  created_at     TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
  -- a district officer only sees one district, so it must be set
  CONSTRAINT chk_system_user_district CHECK (role <> 'DISTRICT_OFFICER' OR district_id IS NOT NULL)
);
CREATE INDEX ix_system_user_district ON system_user (district_id);
COMMENT ON TABLE system_user IS 'UHIS users with one of 5 roles and an ACTIVE/INACTIVE status';
