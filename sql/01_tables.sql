-- 01_tables.sql
-- Creates all designed tables for the EICV7 poverty system.
-- Run on a NEW, empty schema. On your current database every table already exists,
-- so running it there gives ORA-00955.

-- Locations and lookups
CREATE TABLE province (
  province_id   NUMBER,
  province_name VARCHAR2(50) NOT NULL,
  CONSTRAINT pk_province PRIMARY KEY (province_id)
);

CREATE TABLE district (
  district_id   NUMBER,
  province_id   NUMBER       NOT NULL,
  district_name VARCHAR2(60) NOT NULL,
  CONSTRAINT pk_district PRIMARY KEY (district_id),
  CONSTRAINT fk_district_province FOREIGN KEY (province_id) REFERENCES province (province_id)
);

CREATE TABLE area_type (
  area_type_id NUMBER,
  area_name    VARCHAR2(30) NOT NULL,
  CONSTRAINT pk_area_type PRIMARY KEY (area_type_id),
  CONSTRAINT uq_area_name UNIQUE (area_name)
);

CREATE TABLE education_level (
  education_level_id NUMBER,
  education_name     VARCHAR2(100) NOT NULL,
  CONSTRAINT pk_education_level PRIMARY KEY (education_level_id),
  CONSTRAINT uq_education_name UNIQUE (education_name)
);

CREATE TABLE water_source (
  water_source_id NUMBER,
  source_name     VARCHAR2(100) NOT NULL,
  is_clean        NUMBER(1)     NOT NULL,
  CONSTRAINT pk_water_source PRIMARY KEY (water_source_id),
  CONSTRAINT uq_source_name UNIQUE (source_name),
  CONSTRAINT ck_water_clean CHECK (is_clean IN (0, 1))
);

CREATE TABLE electricity_type (
  electricity_type_id NUMBER,
  electricity_name    VARCHAR2(100) NOT NULL,
  CONSTRAINT pk_electricity_type PRIMARY KEY (electricity_type_id),
  CONSTRAINT uq_electricity_name UNIQUE (electricity_name)
);

-- Main tables
CREATE TABLE household_clean (
  household_id VARCHAR2(30),
  district_id  NUMBER    NOT NULL,
  area_type_id NUMBER    NOT NULL,
  hh_size      NUMBER(2) NOT NULL,
  CONSTRAINT pk_household_clean PRIMARY KEY (household_id),
  CONSTRAINT fk_hhc_district FOREIGN KEY (district_id) REFERENCES district (district_id),
  CONSTRAINT fk_hhc_area FOREIGN KEY (area_type_id) REFERENCES area_type (area_type_id),
  CONSTRAINT ck_hhc_size CHECK (hh_size BETWEEN 1 AND 20)
);

CREATE TABLE household_poverty_clean (
  household_id   VARCHAR2(30),
  poverty_status VARCHAR2(20) NOT NULL,
  consumption    NUMBER(12,2),
  quintile       NUMBER(1),
  CONSTRAINT pk_hh_poverty_clean PRIMARY KEY (household_id),
  CONSTRAINT fk_hhp_household FOREIGN KEY (household_id) REFERENCES household_clean (household_id),
  CONSTRAINT ck_hhp_status CHECK (poverty_status IN ('NON_POOR','POOR','EXTREME_POOR')),
  CONSTRAINT ck_hhp_cons CHECK (consumption >= 0),
  CONSTRAINT ck_hhp_quintile CHECK (quintile BETWEEN 1 AND 5)
);

CREATE TABLE person_clean (
  person_id          VARCHAR2(40),
  household_id       VARCHAR2(30) NOT NULL,
  age                NUMBER(3),
  sex                VARCHAR2(10),
  education_level_id NUMBER,
  CONSTRAINT pk_person_clean PRIMARY KEY (person_id),
  CONSTRAINT fk_pc_household FOREIGN KEY (household_id) REFERENCES household_clean (household_id),
  CONSTRAINT fk_pc_education FOREIGN KEY (education_level_id) REFERENCES education_level (education_level_id),
  CONSTRAINT ck_pc_age CHECK (age BETWEEN 0 AND 110),
  CONSTRAINT ck_pc_sex CHECK (sex IN ('MALE','FEMALE'))
);

CREATE TABLE household_service (
  household_id        VARCHAR2(30),
  water_source_id     NUMBER,
  electricity_type_id NUMBER,
  CONSTRAINT pk_hh_service PRIMARY KEY (household_id),
  CONSTRAINT fk_hhs_household FOREIGN KEY (household_id) REFERENCES household_clean (household_id),
  CONSTRAINT fk_hhs_water FOREIGN KEY (water_source_id) REFERENCES water_source (water_source_id),
  CONSTRAINT fk_hhs_elec FOREIGN KEY (electricity_type_id) REFERENCES electricity_type (electricity_type_id)
);

-- Users and roles
CREATE TABLE app_role (
  role_id   NUMBER,
  role_name VARCHAR2(30) NOT NULL,
  CONSTRAINT pk_app_role PRIMARY KEY (role_id),
  CONSTRAINT uq_app_role_name UNIQUE (role_name)
);

CREATE TABLE app_user (
  user_id  NUMBER GENERATED ALWAYS AS IDENTITY,
  username VARCHAR2(50) NOT NULL,
  role_id  NUMBER       NOT NULL,
  status   VARCHAR2(10) DEFAULT 'ACTIVE' NOT NULL,
  CONSTRAINT pk_app_user PRIMARY KEY (user_id),
  CONSTRAINT uq_app_username UNIQUE (username),
  CONSTRAINT fk_user_role FOREIGN KEY (role_id) REFERENCES app_role (role_id),
  CONSTRAINT ck_user_status CHECK (status IN ('ACTIVE','INACTIVE'))
);

-- History, rejects, predictions, alerts
CREATE TABLE audit_log (
  audit_id   NUMBER GENERATED ALWAYS AS IDENTITY,
  changed_at DATE DEFAULT SYSDATE NOT NULL,
  changed_by VARCHAR2(50) NOT NULL,
  action     VARCHAR2(20) NOT NULL,
  table_name VARCHAR2(40) NOT NULL,
  record_id  VARCHAR2(60),
  old_value  VARCHAR2(200),
  new_value  VARCHAR2(200),
  CONSTRAINT pk_audit_log PRIMARY KEY (audit_id)
);

CREATE TABLE load_reject (
  reject_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  source_table VARCHAR2(40) NOT NULL,
  record_key   VARCHAR2(60),
  reason       VARCHAR2(40) NOT NULL,
  raw_data     VARCHAR2(1000),
  rejected_at  DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT pk_load_reject PRIMARY KEY (reject_id)
);

CREATE TABLE poverty_prediction (
  prediction_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  household_id     VARCHAR2(30) NOT NULL,
  method           VARCHAR2(30) NOT NULL,
  predicted_status VARCHAR2(20) NOT NULL,
  predicted_at     DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT pk_prediction PRIMARY KEY (prediction_id),
  CONSTRAINT fk_pred_household FOREIGN KEY (household_id) REFERENCES household_clean (household_id)
);

CREATE TABLE poverty_alert (
  alert_id     NUMBER GENERATED ALWAYS AS IDENTITY,
  household_id VARCHAR2(30)  NOT NULL,
  message      VARCHAR2(200) NOT NULL,
  created_at   DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT pk_alert PRIMARY KEY (alert_id),
  CONSTRAINT fk_alert_household FOREIGN KEY (household_id) REFERENCES household_clean (household_id)
);