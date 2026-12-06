-- =============================================================
-- Clean Water Access Tracker
-- File   : 01_schema.sql
-- Purpose: Core tables, primary keys, foreign keys, constraints
-- Tables : 18 (12 core + staging/load/prediction support)
-- =============================================================

CREATE TABLE provinces (
  province_id    NUMBER(2)     CONSTRAINT pk_provinces PRIMARY KEY,
  province_name  VARCHAR2(40)  CONSTRAINT nn_prov_name NOT NULL
                               CONSTRAINT uq_prov_name UNIQUE
);

CREATE TABLE districts (
  district_id    NUMBER(3)     CONSTRAINT pk_districts PRIMARY KEY,
  province_id    NUMBER(2)     CONSTRAINT nn_dist_prov NOT NULL
                               CONSTRAINT fk_dist_prov REFERENCES provinces(province_id),
  district_name  VARCHAR2(40)  CONSTRAINT nn_dist_name NOT NULL
                               CONSTRAINT uq_dist_name UNIQUE,
  total_households NUMBER(6)   DEFAULT 0 NOT NULL,
  unsafe_water_pct NUMBER(5,2) DEFAULT 0 NOT NULL
                               CONSTRAINT ck_dist_unsafe CHECK (unsafe_water_pct BETWEEN 0 AND 100),
  no_toilet_pct    NUMBER(5,2) DEFAULT 0 NOT NULL
                               CONSTRAINT ck_dist_toilet CHECK (no_toilet_pct BETWEEN 0 AND 100),
  is_flagged     CHAR(1)       DEFAULT 'N' NOT NULL
                               CONSTRAINT ck_dist_flag CHECK (is_flagged IN ('Y','N')),
  flagged_on     DATE
);

CREATE TABLE water_sources (
  source_code    NUMBER(3)     CONSTRAINT pk_water_sources PRIMARY KEY,
  source_name    VARCHAR2(60)  CONSTRAINT nn_src_name NOT NULL,
  safety_class   VARCHAR2(6)   CONSTRAINT nn_src_class NOT NULL
                               CONSTRAINT ck_src_class CHECK (safety_class IN ('SAFE','UNSAFE'))
);

CREATE TABLE toilet_types (
  toilet_code    NUMBER(3)     CONSTRAINT pk_toilet_types PRIMARY KEY,
  toilet_name    VARCHAR2(60)  CONSTRAINT nn_toil_name NOT NULL,
  is_improved    CHAR(1)       CONSTRAINT nn_toil_imp NOT NULL
                               CONSTRAINT ck_toil_imp CHECK (is_improved IN ('Y','N'))
);

CREATE TABLE roles (
  role_id        NUMBER(2)     CONSTRAINT pk_roles PRIMARY KEY,
  role_name      VARCHAR2(20)  CONSTRAINT nn_role_name NOT NULL
                               CONSTRAINT uq_role_name UNIQUE
                               CONSTRAINT ck_role_name CHECK (role_name IN ('CITIZEN','WATER_OFFICER','HEALTH_ANALYST','ADMIN')),
  description    VARCHAR2(200)
);

CREATE TABLE app_users (
  user_id        NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_app_users PRIMARY KEY,
  username       VARCHAR2(30)  CONSTRAINT nn_user_name NOT NULL
                               CONSTRAINT uq_user_name UNIQUE,
  full_name      VARCHAR2(80)  CONSTRAINT nn_user_full NOT NULL,
  role_id        NUMBER(2)     CONSTRAINT nn_user_role NOT NULL
                               CONSTRAINT fk_user_role REFERENCES roles(role_id),
  district_id    NUMBER(3)     CONSTRAINT fk_user_dist REFERENCES districts(district_id),
  is_active      CHAR(1)       DEFAULT 'Y' NOT NULL
                               CONSTRAINT ck_user_active CHECK (is_active IN ('Y','N')),
  created_at     DATE          DEFAULT SYSDATE NOT NULL
);

CREATE TABLE role_permissions (
  role_id        NUMBER(2)     CONSTRAINT fk_perm_role REFERENCES roles(role_id),
  action_name    VARCHAR2(30)  CONSTRAINT nn_perm_action NOT NULL
                               CONSTRAINT ck_perm_action CHECK (action_name IN (
                                 'VIEW_DISTRICT','CREATE_PROJECT','UPDATE_PROJECT','CLOSE_PROJECT',
                                 'RUN_REPORT','RUN_PREDICTION','MANAGE_USERS','LOAD_DATA','ASK_AI')),
  CONSTRAINT pk_role_permissions PRIMARY KEY (role_id, action_name)
);

CREATE TABLE load_runs (
  load_id        NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_load_runs PRIMARY KEY,
  source_file    VARCHAR2(100) CONSTRAINT nn_load_file NOT NULL,
  started_at     TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
  finished_at    TIMESTAMP,
  rows_read      NUMBER        DEFAULT 0 NOT NULL,
  rows_loaded    NUMBER        DEFAULT 0 NOT NULL,
  rows_rejected  NUMBER        DEFAULT 0 NOT NULL,
  rows_fixed     NUMBER        DEFAULT 0 NOT NULL,
  loaded_by      VARCHAR2(30)  CONSTRAINT nn_load_by NOT NULL,
  status         VARCHAR2(10)  DEFAULT 'RUNNING' NOT NULL
                               CONSTRAINT ck_load_status CHECK (status IN ('RUNNING','DONE','FAILED'))
);

CREATE TABLE households (
  household_id     NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_households PRIMARY KEY,
  dhs_case_id      VARCHAR2(20)  CONSTRAINT nn_hh_case NOT NULL
                                 CONSTRAINT uq_hh_case UNIQUE,
  district_id      NUMBER(3)     CONSTRAINT nn_hh_dist NOT NULL
                                 CONSTRAINT fk_hh_dist REFERENCES districts(district_id),
  area_type        CHAR(1)       CONSTRAINT nn_hh_area NOT NULL
                                 CONSTRAINT ck_hh_area CHECK (area_type IN ('U','R')),
  source_code      NUMBER(3)     CONSTRAINT nn_hh_src NOT NULL
                                 CONSTRAINT fk_hh_src REFERENCES water_sources(source_code),
  minutes_to_water NUMBER(4)     CONSTRAINT ck_hh_minutes CHECK (minutes_to_water BETWEEN 0 AND 600),
  water_on_premises CHAR(1)      DEFAULT 'N' NOT NULL
                                 CONSTRAINT ck_hh_prem CHECK (water_on_premises IN ('Y','N')),
  treats_water     CHAR(1)       CONSTRAINT ck_hh_treat CHECK (treats_water IN ('Y','N')),
  toilet_code      NUMBER(3)     CONSTRAINT fk_hh_toilet REFERENCES toilet_types(toilet_code),
  has_electricity  CHAR(1)       CONSTRAINT ck_hh_elec CHECK (has_electricity IN ('Y','N')),
  household_size   NUMBER(3)     CONSTRAINT nn_hh_size NOT NULL
                                 CONSTRAINT ck_hh_size CHECK (household_size BETWEEN 1 AND 50),
  sample_weight    NUMBER(12,6)  CONSTRAINT nn_hh_weight NOT NULL
                                 CONSTRAINT ck_hh_weight CHECK (sample_weight > 0),
  load_id          NUMBER        CONSTRAINT fk_hh_load REFERENCES load_runs(load_id)
);

CREATE TABLE household_members (
  member_id        NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_household_members PRIMARY KEY,
  household_id     NUMBER        CONSTRAINT nn_mem_hh NOT NULL
                                 CONSTRAINT fk_mem_hh REFERENCES households(household_id) ON DELETE CASCADE,
  line_no          NUMBER(3)     CONSTRAINT nn_mem_line NOT NULL,
  sex              CHAR(1)       CONSTRAINT nn_mem_sex NOT NULL
                                 CONSTRAINT ck_mem_sex CHECK (sex IN ('M','F')),
  age_years        NUMBER(3)     CONSTRAINT ck_mem_age CHECK (age_years BETWEEN 0 AND 97),
  education_level  VARCHAR2(10)  CONSTRAINT ck_mem_edu CHECK (education_level IN ('NONE','PRIMARY','SECONDARY','HIGHER')),
  is_usual_resident CHAR(1)      DEFAULT 'Y' NOT NULL
                                 CONSTRAINT ck_mem_res CHECK (is_usual_resident IN ('Y','N')),
  load_id          NUMBER        CONSTRAINT fk_mem_load REFERENCES load_runs(load_id),
  CONSTRAINT uq_mem_line UNIQUE (household_id, line_no)
);

CREATE TABLE water_projects (
  project_id        NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_water_projects PRIMARY KEY,
  district_id       NUMBER(3)     CONSTRAINT nn_proj_dist NOT NULL
                                  CONSTRAINT fk_proj_dist REFERENCES districts(district_id),
  title             VARCHAR2(120) CONSTRAINT nn_proj_title NOT NULL,
  planned_source    NUMBER(3)     CONSTRAINT nn_proj_src NOT NULL
                                  CONSTRAINT fk_proj_src REFERENCES water_sources(source_code),
  families_to_serve NUMBER(6)     CONSTRAINT nn_proj_fam NOT NULL
                                  CONSTRAINT ck_proj_fam CHECK (families_to_serve > 0),
  families_served   NUMBER(6)     DEFAULT 0 NOT NULL
                                  CONSTRAINT ck_proj_served CHECK (families_served >= 0),
  budget_rwf        NUMBER(14)    CONSTRAINT ck_proj_budget CHECK (budget_rwf >= 0),
  status            VARCHAR2(12)  DEFAULT 'PLANNED' NOT NULL
                                  CONSTRAINT ck_proj_status CHECK (status IN ('PLANNED','IN_PROGRESS','CLOSED')),
  start_date        DATE          CONSTRAINT nn_proj_start NOT NULL,
  end_date          DATE,
  created_by        NUMBER        CONSTRAINT nn_proj_cby NOT NULL
                                  CONSTRAINT fk_proj_cby REFERENCES app_users(user_id),
  closed_by         NUMBER        CONSTRAINT fk_proj_clby REFERENCES app_users(user_id),
  created_at        DATE          DEFAULT SYSDATE NOT NULL,
  CONSTRAINT ck_proj_dates  CHECK (end_date IS NULL OR end_date >= start_date),
  CONSTRAINT ck_proj_closed CHECK (status <> 'CLOSED' OR (end_date IS NOT NULL AND closed_by IS NOT NULL))
);

CREATE TABLE district_alerts (
  alert_id       NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_district_alerts PRIMARY KEY,
  district_id    NUMBER(3)     CONSTRAINT nn_alert_dist NOT NULL
                               CONSTRAINT fk_alert_dist REFERENCES districts(district_id),
  alert_type     VARCHAR2(20)  CONSTRAINT nn_alert_type NOT NULL
                               CONSTRAINT ck_alert_type CHECK (alert_type IN ('UNSAFE_WATER','NO_PROJECT','PREDICTION','PROJECT_DONE')),
  message        VARCHAR2(400) CONSTRAINT nn_alert_msg NOT NULL,
  created_at     TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
  is_resolved    CHAR(1)       DEFAULT 'N' NOT NULL
                               CONSTRAINT ck_alert_res CHECK (is_resolved IN ('Y','N'))
);

CREATE TABLE audit_log (
  audit_id       NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_audit_log PRIMARY KEY,
  table_name     VARCHAR2(30)  CONSTRAINT nn_aud_tab NOT NULL,
  record_id      VARCHAR2(40)  CONSTRAINT nn_aud_rec NOT NULL,
  action         VARCHAR2(10)  CONSTRAINT nn_aud_act NOT NULL
                               CONSTRAINT ck_aud_act CHECK (action IN ('INSERT','UPDATE','DELETE','DENIED')),
  column_name    VARCHAR2(30),
  old_value      VARCHAR2(400),
  new_value      VARCHAR2(400),
  done_by        VARCHAR2(30)  CONSTRAINT nn_aud_by NOT NULL,
  done_at        TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL
);

CREATE TABLE stg_households_raw (
  stg_id         NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_stg_households PRIMARY KEY,
  hhid           VARCHAR2(40),
  district_name  VARCHAR2(60),
  province_code  VARCHAR2(10),
  area_code      VARCHAR2(10),
  water_source   VARCHAR2(10),
  minutes_water  VARCHAR2(10),
  treats_water   VARCHAR2(10),
  toilet_type    VARCHAR2(10),
  electricity    VARCHAR2(10),
  hh_size        VARCHAR2(10),
  weight_raw     VARCHAR2(20),
  load_id        NUMBER
);

CREATE TABLE stg_members_raw (
  stg_id         NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_stg_members PRIMARY KEY,
  hhid           VARCHAR2(40),
  line_no        VARCHAR2(10),
  usual_resident VARCHAR2(10),
  sex_code       VARCHAR2(10),
  age_raw        VARCHAR2(10),
  edu_code       VARCHAR2(10),
  load_id        NUMBER
);

CREATE TABLE rejected_rows (
  reject_id      NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_rejected_rows PRIMARY KEY,
  load_id        NUMBER        CONSTRAINT nn_rej_load NOT NULL
                               CONSTRAINT fk_rej_load REFERENCES load_runs(load_id),
  source_table   VARCHAR2(30)  DEFAULT 'STG_HOUSEHOLDS_RAW' NOT NULL,
  stg_id         NUMBER,
  hhid           VARCHAR2(40),
  raw_row        VARCHAR2(400),
  reason_code    VARCHAR2(30)  CONSTRAINT nn_rej_code NOT NULL,
  reason_text    VARCHAR2(300) CONSTRAINT nn_rej_text NOT NULL,
  rejected_at    TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL
);

CREATE TABLE water_access_trend (
  trend_year     NUMBER(4)     CONSTRAINT pk_trend PRIMARY KEY
                               CONSTRAINT ck_trend_year CHECK (trend_year BETWEEN 1990 AND 2100),
  pct_basic      NUMBER(5,2)   CONSTRAINT nn_trend_pct NOT NULL
                               CONSTRAINT ck_trend_pct CHECK (pct_basic BETWEEN 0 AND 100),
  source_name    VARCHAR2(60)  DEFAULT 'World Bank SH.H2O.BASW.ZS' NOT NULL
);

CREATE TABLE predictions (
  prediction_id  NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_predictions PRIMARY KEY,
  target_year    NUMBER(4)     CONSTRAINT nn_pred_year NOT NULL,
  method         VARCHAR2(20)  CONSTRAINT nn_pred_method NOT NULL
                               CONSTRAINT ck_pred_method CHECK (method IN ('LINEAR_TREND','MOVING_AVG')),
  predicted_pct  NUMBER(5,2)   CONSTRAINT nn_pred_pct NOT NULL,
  mae            NUMBER(6,3),
  created_at     TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT uq_pred UNIQUE (target_year, method)
);

CREATE INDEX ix_hh_district ON households(district_id);
CREATE INDEX ix_hh_source   ON households(source_code);
CREATE INDEX ix_proj_dist   ON water_projects(district_id);
CREATE INDEX ix_alert_dist  ON district_alerts(district_id);
CREATE INDEX ix_rej_load    ON rejected_rows(load_id);