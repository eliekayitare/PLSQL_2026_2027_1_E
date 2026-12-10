-- =====================================================================
-- 02_create_tables.sql        run as AIR_QUALITY (connection air_quality_conn)
-- DATABASE DESIGN: 14 tables (+ the staging table from script 01)
-- Rules we follow:
--   * every table has a PRIMARY KEY (pk_...)
--   * links between tables are FOREIGN KEYS (fk_...)
--   * other rules are named too: UNIQUE (uq_...) and CHECK (ck_...)

-- =====================================================================

-- ---------- GROUP 1: who uses the system ----------
CREATE TABLE roles (
  role_id      NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_roles PRIMARY KEY,
  role_name    VARCHAR2(30)  NOT NULL CONSTRAINT uq_roles_name UNIQUE,
  description  VARCHAR2(200)
);

CREATE TABLE app_users (
  user_id     NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_app_users PRIMARY KEY,
  username    VARCHAR2(50)  NOT NULL CONSTRAINT uq_app_users_username UNIQUE,
  full_name   VARCHAR2(100) NOT NULL,
  role_id     NUMBER        NOT NULL CONSTRAINT fk_app_users_role REFERENCES roles (role_id),
  status      VARCHAR2(10)  DEFAULT 'ACTIVE' NOT NULL
              CONSTRAINT ck_app_users_status CHECK (status IN ('ACTIVE', 'INACTIVE')),
  created_at  TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL
);

-- ---------- GROUP 2: reference data (small tables that describe things) ----------
CREATE TABLE sensors (                                  -- one row per motorbike sensor
  sensor_id      NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_sensors PRIMARY KEY,
  device_code    VARCHAR2(60) NOT NULL CONSTRAINT uq_sensors_device UNIQUE,
  status         VARCHAR2(10) DEFAULT 'ACTIVE' NOT NULL
                 CONSTRAINT ck_sensors_status CHECK (status IN ('ACTIVE', 'FAULTY')),
  registered_at  TIMESTAMP    DEFAULT SYSTIMESTAMP NOT NULL
);

CREATE TABLE grid_areas (   -- one row per map tile (area_id = tile_id of the data file)
  area_id     NUMBER(10)   CONSTRAINT pk_grid_areas PRIMARY KEY,
  center_lat  NUMBER(9,6)  NOT NULL,
  center_lon  NUMBER(9,6)  NOT NULL
);

CREATE TABLE aqi_categories (     -- the air quality levels (EPA 2024 PM2.5 table)
  category_id    NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_aqi_categories PRIMARY KEY,
  alert_level    NUMBER(1)     NOT NULL CONSTRAINT uq_aqi_level UNIQUE,   -- 1 = best ... 6 = worst
  category_name  VARCHAR2(40)  NOT NULL CONSTRAINT uq_aqi_name UNIQUE,
  pm25_min       NUMBER(6,1)   NOT NULL CONSTRAINT uq_aqi_pm25_min UNIQUE, -- category starts at this PM2.5
  range_text     VARCHAR2(30),
  health_advice  VARCHAR2(300) NOT NULL
);

-- ---------- GROUP 3: the load (ETL) ----------
CREATE TABLE load_runs (                                -- one row per load; the load report is built from it
  run_id         NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_load_runs PRIMARY KEY,
  started_at     TIMESTAMP    DEFAULT SYSTIMESTAMP NOT NULL,
  finished_at    TIMESTAMP,
  started_by     NUMBER       NOT NULL CONSTRAINT fk_load_runs_user REFERENCES app_users (user_id),
  source_name    VARCHAR2(100),
  rows_read      NUMBER,
  rows_loaded    NUMBER,
  rows_rejected  NUMBER,
  rows_flagged   NUMBER,
  status   VARCHAR2(10) DEFAULT 'RUNNING' NOT NULL
  CONSTRAINT ck_load_runs_status CHECK (status IN ('RUNNING', 'SUCCESS', 'FAILED')),
  message        VARCHAR2(400)
);

CREATE TABLE load_rejects ( -- bad rows are NEVER lost: kept here with the reason
  reject_id     NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_load_rejects PRIMARY KEY,
  run_id        NUMBER       NOT NULL CONSTRAINT fk_load_rejects_run REFERENCES load_runs (run_id),
  file_row      NUMBER,                                   -- row number in the CSV file
  reason_code   VARCHAR2(30) NOT NULL,
  raw_device    VARCHAR2(60),
  raw_datetime  VARCHAR2(60),
  raw_lat       VARCHAR2(60),
  raw_lon       VARCHAR2(60),
  raw_pm25      VARCHAR2(60),
  raw_speed     VARCHAR2(60),
  raw_tile_id   VARCHAR2(60),
  rejected_at   TIMESTAMP    DEFAULT SYSTIMESTAMP NOT NULL
);

CREATE TABLE air_readings (   -- the CLEAN readings (the big table)
  reading_id     NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_air_readings PRIMARY KEY,
  run_id      NUMBER NOT NULL CONSTRAINT fk_readings_run    REFERENCES load_runs (run_id),
  sensor_id  NUMBER NOT NULL CONSTRAINT fk_readings_sensor REFERENCES sensors (sensor_id),
  area_id   NUMBER(10)   NOT NULL CONSTRAINT fk_readings_area   REFERENCES grid_areas (area_id),
  file_row   NUMBER,       -- where this reading came from in the CSV
  reading_time_utc    TIMESTAMP    NOT NULL,
  reading_time_local  TIMESTAMP    NOT NULL,              -- Kigali time = UTC + 2 hours
  latitude     NUMBER(9,6)  NOT NULL,
  longitude   NUMBER(9,6)  NOT NULL,
  pm25         NUMBER(8,2)  NOT NULL,
  speed        NUMBER(8,1),
  quality_flag    VARCHAR2(10) DEFAULT 'OK' NOT NULL
  CONSTRAINT ck_readings_flag CHECK (quality_flag IN ('OK', 'FLAGGED')),
  -- one sensor cannot have two readings in the same second: this blocks duplicates
  CONSTRAINT uq_readings_sensor_time UNIQUE (sensor_id, reading_time_utc)
);

-- ---------- GROUP 4: analysis, alerts and prediction ----------
CREATE TABLE hourly_area_stats (                        -- average PM2.5 of one area in one hour
  stat_id    NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_hourly_stats PRIMARY KEY,
  area_id    NUMBER(10)  NOT NULL CONSTRAINT fk_hourly_area REFERENCES grid_areas (area_id),
  hour_start TIMESTAMP   NOT NULL,                  -- local time, start of the hour
  avg_pm25    NUMBER(8,2) NOT NULL,
  reading_count    NUMBER      NOT NULL,
  confidence  VARCHAR2(10) NOT NULL
  CONSTRAINT ck_hourly_confidence CHECK (confidence IN ('NORMAL', 'LOW')),
  category_id  NUMBER NOT NULL CONSTRAINT fk_hourly_category REFERENCES aqi_categories (category_id),
  CONSTRAINT uq_hourly_area_hour UNIQUE (area_id, hour_start)
);

CREATE TABLE alerts (
  alert_id   NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_alerts PRIMARY KEY,
  area_id   NUMBER(10)  NOT NULL CONSTRAINT fk_alerts_area     REFERENCES grid_areas (area_id),
  stat_id  NUMBER CONSTRAINT fk_alerts_stat  REFERENCES hourly_area_stats (stat_id),
  category_id  NUMBER  NOT NULL CONSTRAINT fk_alerts_category REFERENCES aqi_categories (category_id),
  avg_pm25  NUMBER(8,2) NOT NULL,
  source  VARCHAR2(12) DEFAULT 'MEASURED' NOT NULL
   CONSTRAINT ck_alerts_source CHECK (source IN ('MEASURED', 'PREDICTED')),
  status       VARCHAR2(15) DEFAULT 'OPEN' NOT NULL
   CONSTRAINT ck_alerts_status CHECK (status IN ('OPEN', 'ACKNOWLEDGED', 'CLOSED')),
  created_at   TIMESTAMP   DEFAULT SYSTIMESTAMP NOT NULL,
  handled_by   NUMBER      CONSTRAINT fk_alerts_user REFERENCES app_users (user_id),
  handled_at   TIMESTAMP
);

CREATE TABLE alert_subscriptions (  -- a citizen asks to follow an area
  subscription_id  NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_alert_subs PRIMARY KEY,
  user_id   NUMBER NOT NULL CONSTRAINT fk_subs_user REFERENCES app_users (user_id),
  area_id   NUMBER(10)  NOT NULL CONSTRAINT fk_subs_area REFERENCES grid_areas (area_id),
  created_at TIMESTAMP   DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT uq_subs_user_area UNIQUE (user_id, area_id)
);

CREATE TABLE predictions (  -- Python saves its predictions here
  prediction_id  NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_predictions PRIMARY KEY,
  area_id        NUMBER(10)  NOT NULL CONSTRAINT fk_predictions_area REFERENCES grid_areas (area_id),
  target_hour    TIMESTAMP   NOT NULL,
  method         VARCHAR2(30) NOT NULL,
  predicted_pm25 NUMBER(8,2) NOT NULL,
  category_id    NUMBER      NOT NULL CONSTRAINT fk_predictions_category REFERENCES aqi_categories (category_id),
  created_at     TIMESTAMP   DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT uq_predictions UNIQUE (area_id, target_hour, method)
);

CREATE TABLE prediction_eval (   -- how good each method was on the test period
  eval_id    NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_prediction_eval PRIMARY KEY,
  method     VARCHAR2(30) NOT NULL,
  test_rows     NUMBER   NOT NULL,
  mae      NUMBER(10,3) NOT NULL,
  rmse   NUMBER(10,3) NOT NULL,
  r2     NUMBER(10,3),
  evaluated_at  TIMESTAMP    DEFAULT SYSTIMESTAMP NOT NULL
);

-- ---------- GROUP 5: history ----------
CREATE TABLE audit_log (                               
  audit_id    NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_audit_log PRIMARY KEY,
  changed_at  TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
  changed_by  NUMBER        CONSTRAINT fk_audit_user REFERENCES app_users (user_id),
  action      VARCHAR2(30)  NOT NULL,
  table_name  VARCHAR2(30)  NOT NULL,
  record_id   NUMBER,
  old_value   VARCHAR2(400),
  new_value   VARCHAR2(400)
);


