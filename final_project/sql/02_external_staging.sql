-- =============================================================
-- Final Project | Phase 3 : create_tables
-- Author : Keza Edwina | ID: 28073
-- =============================================================
-- Project : Global Earthquake Monitoring and Alert System
-- Run as  : quake_owner (connection QUAKE_DB), service XEPDB1
-- Purpose : create the 12 core tables with keys and constraints,
--           and load the lookup data (roles, alert levels)
-- =============================================================

SET SERVEROUTPUT ON

-- 1. Drop old versions (children first) so the script can be rerun
BEGIN
  FOR t IN (SELECT table_name FROM user_tables
            WHERE table_name IN ('PREDICTIONS','MONTHLY_REGION_COUNTS','AUDIT_LOG',
                                 'LOAD_REPORT','REJECTED_ROWS','ALERTS',
                                 'EARTHQUAKE_EVENTS','ALERT_LEVELS','MAGNITUDE_TYPES',
                                 'REGIONS','USERS','ROLES')) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
  END LOOP;
END;
/

-- 2. Roles and users
CREATE TABLE roles (
  role_id    NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  role_name  VARCHAR2(30) NOT NULL UNIQUE
);

CREATE TABLE users (
  user_id     NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  username    VARCHAR2(50)  NOT NULL UNIQUE,
  full_name   VARCHAR2(100) NOT NULL,
  role_id     NUMBER NOT NULL REFERENCES roles(role_id),
  is_active   CHAR(1) DEFAULT 'Y' NOT NULL CHECK (is_active IN ('Y','N')),
  last_login  DATE,
  created_at  TIMESTAMP DEFAULT SYSTIMESTAMP
);

-- 3. Lookup tables
CREATE TABLE regions (
  region_id    NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  region_name  VARCHAR2(200) NOT NULL UNIQUE
);

CREATE TABLE magnitude_types (
  mag_type_code  VARCHAR2(10) PRIMARY KEY,
  description    VARCHAR2(100)
);

CREATE TABLE alert_levels (
  level_id       NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  level_name     VARCHAR2(20) NOT NULL UNIQUE,
  min_magnitude  NUMBER(4,1) NOT NULL,
  max_magnitude  NUMBER(4,1) NOT NULL,
  CONSTRAINT ck_level_range CHECK (min_magnitude < max_magnitude)
);

-- 4. Core table: clean earthquake events
CREATE TABLE earthquake_events (
  event_id          NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  usgs_id           VARCHAR2(50) NOT NULL UNIQUE,
  event_date        DATE NOT NULL,
  latitude          NUMBER(8,5) NOT NULL,
  longitude         NUMBER(8,5) NOT NULL,
  depth_km          NUMBER(8,2),
  depth_missing     CHAR(1) DEFAULT 'N' NOT NULL,
  magnitude         NUMBER(3,1) NOT NULL,
  mag_type_code     VARCHAR2(10) REFERENCES magnitude_types(mag_type_code),
  magnitude_class   VARCHAR2(40),
  region_id         NUMBER REFERENCES regions(region_id),
  location_desc     VARCHAR2(300),
  review_status     VARCHAR2(30),
  n_stations        NUMBER,
  azimuthal_gap     NUMBER,
  min_station_dist  NUMBER,
  rms               NUMBER,
  loaded_at         TIMESTAMP DEFAULT SYSTIMESTAMP,
  CONSTRAINT ck_lat   CHECK (latitude  BETWEEN -90  AND 90),
  CONSTRAINT ck_lon   CHECK (longitude BETWEEN -180 AND 180),
  CONSTRAINT ck_depth CHECK (depth_km IS NULL OR depth_km >= 0),
  CONSTRAINT ck_mag   CHECK (magnitude BETWEEN 0 AND 10),
  CONSTRAINT ck_depth_missing CHECK (depth_missing IN ('Y','N'))
);

-- 5. Alerts
CREATE TABLE alerts (
  alert_id         NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  event_id         NUMBER NOT NULL REFERENCES earthquake_events(event_id),
  level_id         NUMBER NOT NULL REFERENCES alert_levels(level_id),
  status           VARCHAR2(15) DEFAULT 'OPEN' NOT NULL,
  created_at       TIMESTAMP DEFAULT SYSTIMESTAMP,
  acknowledged_by  NUMBER REFERENCES users(user_id),
  acknowledged_at  TIMESTAMP,
  response_note    VARCHAR2(500),
  CONSTRAINT ck_alert_status CHECK (status IN ('OPEN','ACKNOWLEDGED','CLOSED'))
);

-- 6. Data-quality tables
CREATE TABLE rejected_rows (
  reject_id      NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  stg_id         NUMBER,
  usgs_id        VARCHAR2(50),
  raw_date       VARCHAR2(20),
  raw_magnitude  VARCHAR2(30),
  reject_reason  VARCHAR2(200) NOT NULL,
  rejected_at    TIMESTAMP DEFAULT SYSTIMESTAMP
);

CREATE TABLE load_report (
  report_id      NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  run_at         TIMESTAMP DEFAULT SYSTIMESTAMP,
  rows_read      NUMBER,
  rows_loaded    NUMBER,
  rows_rejected  NUMBER
);

-- 7. History / audit log
CREATE TABLE audit_log (
  audit_id    NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  table_name  VARCHAR2(50) NOT NULL,
  action      VARCHAR2(10) NOT NULL,
  record_id   VARCHAR2(50),
  changed_by  VARCHAR2(50) DEFAULT USER,
  changed_at  TIMESTAMP DEFAULT SYSTIMESTAMP,
  old_value   VARCHAR2(500),
  new_value   VARCHAR2(500)
);

-- 8. Prediction tables
CREATE TABLE monthly_region_counts (
  region_id    NUMBER NOT NULL REFERENCES regions(region_id),
  count_year   NUMBER(4) NOT NULL,
  count_month  NUMBER(2) NOT NULL,
  event_count  NUMBER NOT NULL,
  CONSTRAINT pk_monthly PRIMARY KEY (region_id, count_year, count_month)
);

CREATE TABLE predictions (
  prediction_id    NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  region_id        NUMBER NOT NULL REFERENCES regions(region_id),
  target_year      NUMBER(4) NOT NULL,
  target_month     NUMBER(2) NOT NULL,
  method           VARCHAR2(30) NOT NULL,
  predicted_count  NUMBER(10,2),
  created_at       TIMESTAMP DEFAULT SYSTIMESTAMP
);

-- 9. Lookup data
INSERT INTO roles (role_name) VALUES ('SEISMOLOGIST');
INSERT INTO roles (role_name) VALUES ('EMERGENCY_OFFICER');
INSERT INTO roles (role_name) VALUES ('ADMIN');

INSERT INTO alert_levels (level_name, min_magnitude, max_magnitude) VALUES ('MINOR',    0, 5);
INSERT INTO alert_levels (level_name, min_magnitude, max_magnitude) VALUES ('MODERATE', 5, 6);
INSERT INTO alert_levels (level_name, min_magnitude, max_magnitude) VALUES ('STRONG',   6, 7);
INSERT INTO alert_levels (level_name, min_magnitude, max_magnitude) VALUES ('MAJOR',    7, 10.1);
COMMIT;

-- 10. Verify
SELECT COUNT(*) AS tables_created FROM user_tables
WHERE table_name NOT IN ('EXT_EARTHQUAKES','STG_EARTHQUAKES');

SELECT * FROM roles;
SELECT level_name, min_magnitude, max_magnitude FROM alert_levels ORDER BY min_magnitude;