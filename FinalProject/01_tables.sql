/*
  Project : Youth Jobs Tracker
  Student : Keza Uluat Kendra (29083)
  Course  : INSY 8311 Database Development with PL/SQL
  File    : 01_tables.sql
  Purpose : Create all tables with primary keys, foreign keys and constraints
  Run as  : youth_jobs
*/

CREATE TABLE provinces (
  province_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  province_name  VARCHAR2(50) NOT NULL,
  CONSTRAINT pk_provinces PRIMARY KEY (province_id),
  CONSTRAINT uq_provinces_name UNIQUE (province_name)
);

CREATE TABLE districts (
  district_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  district_name  VARCHAR2(50) NOT NULL,
  province_id    NUMBER NOT NULL,
  CONSTRAINT pk_districts PRIMARY KEY (district_id),
  CONSTRAINT uq_districts_name UNIQUE (district_name),
  CONSTRAINT fk_districts_province FOREIGN KEY (province_id) REFERENCES provinces (province_id)
);

CREATE TABLE education_levels (
  education_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  education_name  VARCHAR2(50) NOT NULL,
  CONSTRAINT pk_education_levels PRIMARY KEY (education_id),
  CONSTRAINT uq_education_name UNIQUE (education_name)
);

CREATE TABLE occupations (
  occupation_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  occupation_name  VARCHAR2(100) NOT NULL,
  CONSTRAINT pk_occupations PRIMARY KEY (occupation_id),
  CONSTRAINT uq_occupations_name UNIQUE (occupation_name)
);

CREATE TABLE persons (
  person_id       NUMBER NOT NULL,
  household_id    NUMBER NOT NULL,
  district_id     NUMBER NOT NULL,
  area_type       VARCHAR2(10) NOT NULL,
  sex             VARCHAR2(10) NOT NULL,
  age             NUMBER(3) NOT NULL,
  education_id    NUMBER NOT NULL,
  labour_status   VARCHAR2(20) NOT NULL,
  occupation_id   NUMBER,
  sector          VARCHAR2(20),
  usual_hours     NUMBER(5,1),
  long_hours_flag CHAR(1) DEFAULT 'N' NOT NULL,
  survey_weight   NUMBER(12,5) NOT NULL,
  survey_year     NUMBER(4) NOT NULL,
  CONSTRAINT pk_persons PRIMARY KEY (person_id),
  CONSTRAINT fk_persons_district FOREIGN KEY (district_id) REFERENCES districts (district_id),
  CONSTRAINT fk_persons_education FOREIGN KEY (education_id) REFERENCES education_levels (education_id),
  CONSTRAINT fk_persons_occupation FOREIGN KEY (occupation_id) REFERENCES occupations (occupation_id),
  CONSTRAINT ck_persons_area CHECK (area_type IN ('Urban', 'Rural')),
  CONSTRAINT ck_persons_sex CHECK (sex IN ('Male', 'Female')),
  CONSTRAINT ck_persons_age CHECK (age BETWEEN 16 AND 120),
  CONSTRAINT ck_persons_status CHECK (labour_status IN ('Employed', 'Unemployed', 'Out of labour force')),
  CONSTRAINT ck_persons_hours CHECK (usual_hours BETWEEN 0 AND 168),
  CONSTRAINT ck_persons_flag CHECK (long_hours_flag IN ('Y', 'N')),
  CONSTRAINT ck_persons_weight CHECK (survey_weight > 0)
);

CREATE TABLE roles (
  role_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  role_name  VARCHAR2(30) NOT NULL,
  CONSTRAINT pk_roles PRIMARY KEY (role_id),
  CONSTRAINT uq_roles_name UNIQUE (role_name)
);

CREATE TABLE role_permissions (
  role_id      NUMBER NOT NULL,
  action_name  VARCHAR2(40) NOT NULL,
  CONSTRAINT pk_role_permissions PRIMARY KEY (role_id, action_name),
  CONSTRAINT fk_role_permissions_role FOREIGN KEY (role_id) REFERENCES roles (role_id)
);

CREATE TABLE app_users (
  user_id      NUMBER GENERATED ALWAYS AS IDENTITY,
  username     VARCHAR2(30) NOT NULL,
  full_name    VARCHAR2(100) NOT NULL,
  role_id      NUMBER NOT NULL,
  district_id  NUMBER,
  status       VARCHAR2(10) DEFAULT 'ACTIVE' NOT NULL,
  created_at   DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT pk_app_users PRIMARY KEY (user_id),
  CONSTRAINT uq_app_users_username UNIQUE (username),
  CONSTRAINT fk_app_users_role FOREIGN KEY (role_id) REFERENCES roles (role_id),
  CONSTRAINT fk_app_users_district FOREIGN KEY (district_id) REFERENCES districts (district_id),
  CONSTRAINT ck_app_users_status CHECK (status IN ('ACTIVE', 'INACTIVE'))
);

CREATE TABLE training_programs (
  program_id     NUMBER GENERATED ALWAYS AS IDENTITY,
  program_name   VARCHAR2(100) NOT NULL,
  district_id    NUMBER NOT NULL,
  created_by     NUMBER NOT NULL,
  total_places   NUMBER(5) NOT NULL,
  filled_places  NUMBER(5) DEFAULT 0 NOT NULL,
  status         VARCHAR2(10) DEFAULT 'OPEN' NOT NULL,
  start_date     DATE NOT NULL,
  created_at     DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT pk_training_programs PRIMARY KEY (program_id),
  CONSTRAINT fk_programs_district FOREIGN KEY (district_id) REFERENCES districts (district_id),
  CONSTRAINT fk_programs_created_by FOREIGN KEY (created_by) REFERENCES app_users (user_id),
  CONSTRAINT ck_programs_places CHECK (total_places > 0),
  CONSTRAINT ck_programs_filled CHECK (filled_places BETWEEN 0 AND total_places),
  CONSTRAINT ck_programs_status CHECK (status IN ('OPEN', 'FULL', 'CLOSED'))
);

CREATE TABLE enrollments (
  enrollment_id  NUMBER GENERATED ALWAYS AS IDENTITY,
  program_id     NUMBER NOT NULL,
  user_id        NUMBER NOT NULL,
  enrolled_at    DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT pk_enrollments PRIMARY KEY (enrollment_id),
  CONSTRAINT fk_enrollments_program FOREIGN KEY (program_id) REFERENCES training_programs (program_id),
  CONSTRAINT fk_enrollments_user FOREIGN KEY (user_id) REFERENCES app_users (user_id),
  CONSTRAINT uq_enrollments UNIQUE (program_id, user_id)
);

CREATE TABLE district_alerts (
  alert_id     NUMBER GENERATED ALWAYS AS IDENTITY,
  district_id  NUMBER NOT NULL,
  alert_type   VARCHAR2(30) NOT NULL,
  message      VARCHAR2(400) NOT NULL,
  created_at   DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT pk_district_alerts PRIMARY KEY (alert_id),
  CONSTRAINT fk_alerts_district FOREIGN KEY (district_id) REFERENCES districts (district_id)
);

CREATE TABLE district_year_stats (
  district_id          NUMBER NOT NULL,
  survey_year          NUMBER(4) NOT NULL,
  youth_labour_force   NUMBER NOT NULL,
  youth_unemployed     NUMBER NOT NULL,
  youth_unemp_rate     NUMBER(5,2),
  CONSTRAINT pk_district_year_stats PRIMARY KEY (district_id, survey_year),
  CONSTRAINT fk_year_stats_district FOREIGN KEY (district_id) REFERENCES districts (district_id),
  CONSTRAINT ck_year_stats_rate CHECK (youth_unemp_rate BETWEEN 0 AND 100)
);

CREATE TABLE district_predictions (
  prediction_id   NUMBER GENERATED ALWAYS AS IDENTITY,
  district_id     NUMBER NOT NULL,
  target_year     NUMBER(4) NOT NULL,
  method          VARCHAR2(30) NOT NULL,
  predicted_rate  NUMBER(5,2) NOT NULL,
  created_at      DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT pk_district_predictions PRIMARY KEY (prediction_id),
  CONSTRAINT fk_predictions_district FOREIGN KEY (district_id) REFERENCES districts (district_id),
  CONSTRAINT ck_predictions_method CHECK (method IN ('MOVING_AVERAGE', 'LINEAR_TREND'))
);

CREATE TABLE audit_log (
  audit_id     NUMBER GENERATED ALWAYS AS IDENTITY,
  changed_at   DATE DEFAULT SYSDATE NOT NULL,
  changed_by   VARCHAR2(30) NOT NULL,
  action       VARCHAR2(20) NOT NULL,
  table_name   VARCHAR2(30) NOT NULL,
  record_id    NUMBER,
  old_value    VARCHAR2(400),
  new_value    VARCHAR2(400),
  CONSTRAINT pk_audit_log PRIMARY KEY (audit_id)
);

CREATE TABLE stg_lfs (
  person_id      VARCHAR2(50),
  household_id   VARCHAR2(50),
  province       VARCHAR2(100),
  district       VARCHAR2(100),
  urban_rural    VARCHAR2(50),
  sex            VARCHAR2(50),
  age            VARCHAR2(50),
  education      VARCHAR2(100),
  labour_status  VARCHAR2(100),
  occupation     VARCHAR2(200),
  sector         VARCHAR2(100),
  usual_hours    VARCHAR2(50),
  survey_weight  VARCHAR2(50),
  survey_year    VARCHAR2(50)
);

CREATE TABLE load_runs (
  load_run_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  started_at     DATE DEFAULT SYSDATE NOT NULL,
  finished_at    DATE,
  rows_read      NUMBER DEFAULT 0,
  rows_loaded    NUMBER DEFAULT 0,
  rows_rejected  NUMBER DEFAULT 0,
  CONSTRAINT pk_load_runs PRIMARY KEY (load_run_id)
);

CREATE TABLE load_rejects (
  reject_id      NUMBER GENERATED ALWAYS AS IDENTITY,
  load_run_id    NUMBER NOT NULL,
  reason         VARCHAR2(30) NOT NULL,
  raw_person_id  VARCHAR2(50),
  raw_district   VARCHAR2(100),
  raw_age        VARCHAR2(50),
  raw_status     VARCHAR2(100),
  raw_hours      VARCHAR2(50),
  CONSTRAINT pk_load_rejects PRIMARY KEY (reject_id),
  CONSTRAINT fk_rejects_run FOREIGN KEY (load_run_id) REFERENCES load_runs (load_run_id)
);
