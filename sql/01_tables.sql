-- =====================================================================
-- 01_tables.sql  (run as RSAMS)
-- Production schema: security, reference (lookup), core transactional,
-- ETL, audit, prediction and alert tables.  3NF: every coded attribute in
-- the core tables references a lookup table; derived columns are filled
-- by triggers (see 05_triggers.sql).
-- =====================================================================

-- ---------- 1. SECURITY ------------------------------------------------
CREATE TABLE roles (
  role_id      NUMBER(2)     CONSTRAINT pk_roles PRIMARY KEY,
  role_code    VARCHAR2(30)  NOT NULL CONSTRAINT uq_roles_code UNIQUE
               CONSTRAINT ck_roles_code CHECK (role_code IN ('ADMIN','DATA_OFFICER','ANALYST')),
  role_name    VARCHAR2(60)  NOT NULL,
  description  VARCHAR2(400)
);

CREATE TABLE app_users (
  user_id        NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_app_users PRIMARY KEY,
  username       VARCHAR2(30)  NOT NULL CONSTRAINT uq_app_users_username UNIQUE
                 CONSTRAINT ck_app_users_username CHECK (REGEXP_LIKE(username, '^[a-z][a-z0-9_.]{2,29}$')),
  full_name      VARCHAR2(100) NOT NULL,
  email          VARCHAR2(120) CONSTRAINT ck_app_users_email
                 CHECK (email IS NULL OR REGEXP_LIKE(email, '^[^@ ]+@[^@ ]+\.[^@ ]+$')),
  password_hash  VARCHAR2(64)  NOT NULL,
  role_id        NUMBER(2)     NOT NULL CONSTRAINT fk_app_users_role REFERENCES roles(role_id),
  is_active      CHAR(1)       DEFAULT 'Y' NOT NULL CONSTRAINT ck_app_users_active CHECK (is_active IN ('Y','N')),
  failed_logins  NUMBER(2)     DEFAULT 0 NOT NULL CONSTRAINT ck_app_users_failed CHECK (failed_logins >= 0),
  last_login     TIMESTAMP,
  created_by     VARCHAR2(30),
  created_at     TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
  updated_by     VARCHAR2(30),
  updated_at     TIMESTAMP
);

-- ---------- 2. REFERENCE / LOOKUP DATA ---------------------------------
CREATE TABLE police_forces (
  police_force_code  NUMBER(3)     CONSTRAINT pk_police_forces PRIMARY KEY,
  force_name         VARCHAR2(100) NOT NULL,
  nation             VARCHAR2(20)  CONSTRAINT ck_police_forces_nation
                     CHECK (nation IN ('England','Wales','Scotland','Other'))
);

CREATE TABLE local_authorities (
  la_code   VARCHAR2(9)   CONSTRAINT pk_local_authorities PRIMARY KEY,
  la_name   VARCHAR2(100) NOT NULL
);

CREATE TABLE severity_levels (
  severity_code  NUMBER(1)    CONSTRAINT pk_severity_levels PRIMARY KEY
                 CONSTRAINT ck_severity_code CHECK (severity_code IN (1,2,3)),
  severity_name  VARCHAR2(20) NOT NULL CONSTRAINT uq_severity_name UNIQUE
);

CREATE TABLE vehicle_types (
  vehicle_type_code  NUMBER(3)     CONSTRAINT pk_vehicle_types PRIMARY KEY,
  vehicle_type_name  VARCHAR2(100) NOT NULL,
  vehicle_group      VARCHAR2(30)  NOT NULL
);

CREATE TABLE weather_conditions (
  weather_code  NUMBER(2)     CONSTRAINT pk_weather_conditions PRIMARY KEY,
  weather_name  VARCHAR2(100) NOT NULL
);

CREATE TABLE road_surfaces (
  surface_code  NUMBER(2)     CONSTRAINT pk_road_surfaces PRIMARY KEY,
  surface_name  VARCHAR2(100) NOT NULL
);

CREATE TABLE light_conditions (
  light_code  NUMBER(2)     CONSTRAINT pk_light_conditions PRIMARY KEY,
  light_name  VARCHAR2(100) NOT NULL
);

CREATE TABLE road_types (
  road_type_code  NUMBER(2)     CONSTRAINT pk_road_types PRIMARY KEY,
  road_type_name  VARCHAR2(100) NOT NULL
);

-- Generic code list for the remaining (less used) coded attributes
CREATE TABLE lookup_codes (
  field_name  VARCHAR2(60)  NOT NULL,
  code        NUMBER(4)     NOT NULL,
  label       VARCHAR2(200) NOT NULL,
  CONSTRAINT pk_lookup_codes PRIMARY KEY (field_name, code)
);

-- ---------- 3. CORE TRANSACTIONAL DATA ---------------------------------
CREATE TABLE collisions (
  collision_index        VARCHAR2(13) CONSTRAINT pk_collisions PRIMARY KEY,   -- Rule 1
  collision_ref_no       VARCHAR2(10) NOT NULL,
  collision_year         NUMBER(4)    NOT NULL,
  collision_date         DATE         NOT NULL,
  collision_time         VARCHAR2(5)  CONSTRAINT ck_coll_time
                         CHECK (collision_time IS NULL OR REGEXP_LIKE(collision_time, '^([01][0-9]|2[0-3]):[0-5][0-9]$')),
  day_of_week            NUMBER(1)    CONSTRAINT ck_coll_dow CHECK (day_of_week BETWEEN 1 AND 7),
  police_force_code      NUMBER(3)    NOT NULL CONSTRAINT fk_coll_force REFERENCES police_forces(police_force_code),
  la_code                VARCHAR2(9)  CONSTRAINT fk_coll_la REFERENCES local_authorities(la_code),
  latitude               NUMBER(9,6)  NOT NULL CONSTRAINT ck_coll_lat CHECK (latitude  BETWEEN 49 AND 61),
  longitude              NUMBER(9,6)  NOT NULL CONSTRAINT ck_coll_lon CHECK (longitude BETWEEN -9 AND 3),
  easting_osgr           NUMBER(7),
  northing_osgr          NUMBER(7),
  severity_code          NUMBER(1)    NOT NULL CONSTRAINT fk_coll_severity REFERENCES severity_levels(severity_code),
  number_of_vehicles     NUMBER(3)    DEFAULT 0 NOT NULL CONSTRAINT ck_coll_nveh CHECK (number_of_vehicles >= 0),
  number_of_casualties   NUMBER(4)    DEFAULT 0 NOT NULL CONSTRAINT ck_coll_ncas CHECK (number_of_casualties >= 0),
  first_road_class       NUMBER(2),
  first_road_number      NUMBER(5),
  second_road_class      NUMBER(2),
  road_type_code         NUMBER(2)    CONSTRAINT fk_coll_road_type REFERENCES road_types(road_type_code),
  speed_limit            NUMBER(3)    CONSTRAINT ck_coll_speed CHECK (speed_limit IN (20,30,40,50,60,70)),
  junction_detail        NUMBER(3),
  junction_control       NUMBER(3),
  pedestrian_crossing    NUMBER(3),
  light_code             NUMBER(2)    CONSTRAINT fk_coll_light   REFERENCES light_conditions(light_code),
  weather_code           NUMBER(2)    CONSTRAINT fk_coll_weather REFERENCES weather_conditions(weather_code),
  surface_code           NUMBER(2)    CONSTRAINT fk_coll_surface REFERENCES road_surfaces(surface_code),
  special_conditions     NUMBER(3),
  carriageway_hazards    NUMBER(3),
  urban_rural            NUMBER(1)    CONSTRAINT ck_coll_urban CHECK (urban_rural IN (1,2,3)),
  police_attended        NUMBER(1),
  trunk_road_flag        NUMBER(1),
  lsoa_code              VARCHAR2(9),
  -- derived columns (populated by trigger trg_collisions_biu)
  collision_month        NUMBER(2),
  hour_of_day            NUMBER(2),
  is_weekend             CHAR(1)      CONSTRAINT ck_coll_weekend CHECK (is_weekend IN ('Y','N')),
  is_dark                CHAR(1)      CONSTRAINT ck_coll_dark CHECK (is_dark IN ('Y','N')),
  -- data quality workflow
  is_verified            CHAR(1)      DEFAULT 'N' NOT NULL CONSTRAINT ck_coll_verified CHECK (is_verified IN ('Y','N')),
  verified_by            VARCHAR2(30),
  verified_at            TIMESTAMP,
  created_by             VARCHAR2(30),
  created_at             TIMESTAMP    DEFAULT SYSTIMESTAMP,
  updated_by             VARCHAR2(30),
  updated_at             TIMESTAMP
);
CREATE INDEX ix_coll_force   ON collisions(police_force_code);
CREATE INDEX ix_coll_la      ON collisions(la_code);
CREATE INDEX ix_coll_date    ON collisions(collision_date);
CREATE INDEX ix_coll_sev     ON collisions(severity_code);
CREATE INDEX ix_coll_weather ON collisions(weather_code);

CREATE TABLE vehicles (
  vehicle_id            NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_vehicles PRIMARY KEY,
  collision_index       VARCHAR2(13) NOT NULL CONSTRAINT fk_veh_collision REFERENCES collisions(collision_index),  -- Rule 2
  vehicle_reference     NUMBER(3)    NOT NULL CONSTRAINT ck_veh_ref CHECK (vehicle_reference >= 1),
  vehicle_type_code     NUMBER(3)    CONSTRAINT fk_veh_type REFERENCES vehicle_types(vehicle_type_code),
  towing_articulation   NUMBER(2),
  vehicle_manoeuvre     NUMBER(3),
  junction_location     NUMBER(2),
  skidding_overturning  NUMBER(2),
  hit_object_in_cway    NUMBER(3),
  vehicle_leaving_cway  NUMBER(2),
  hit_object_off_cway   NUMBER(3),
  first_point_impact    NUMBER(2),
  journey_purpose       NUMBER(2),
  sex_of_driver         NUMBER(1)    CONSTRAINT ck_veh_sex CHECK (sex_of_driver IN (1,2,3)),
  age_of_driver         NUMBER(3)    CONSTRAINT ck_veh_age CHECK (age_of_driver BETWEEN 5 AND 110),
  age_band_of_driver    NUMBER(2),
  engine_capacity_cc    NUMBER(6)    CONSTRAINT ck_veh_engine CHECK (engine_capacity_cc BETWEEN 1 AND 20000),
  propulsion_code       NUMBER(2),
  generic_make_model    VARCHAR2(60),
  driver_imd_decile     NUMBER(2),
  escooter_flag         NUMBER(1),
  created_by            VARCHAR2(30),
  created_at            TIMESTAMP DEFAULT SYSTIMESTAMP,
  updated_by            VARCHAR2(30),
  updated_at            TIMESTAMP,
  CONSTRAINT uq_veh_coll_ref UNIQUE (collision_index, vehicle_reference)       -- Rule 4
);
CREATE INDEX ix_veh_type ON vehicles(vehicle_type_code);

CREATE TABLE casualties (
  casualty_id           NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_casualties PRIMARY KEY,
  collision_index       VARCHAR2(13) NOT NULL CONSTRAINT fk_cas_collision REFERENCES collisions(collision_index), -- Rule 3
  vehicle_reference     NUMBER(3)    NOT NULL,
  casualty_reference    NUMBER(4)    NOT NULL CONSTRAINT ck_cas_ref CHECK (casualty_reference >= 1),
  casualty_class        NUMBER(1)    NOT NULL CONSTRAINT ck_cas_class CHECK (casualty_class IN (1,2,3)),
  sex_of_casualty       NUMBER(1)    CONSTRAINT ck_cas_sex CHECK (sex_of_casualty IN (1,2,9)),
  age_of_casualty       NUMBER(3)    CONSTRAINT ck_cas_age CHECK (age_of_casualty BETWEEN 0 AND 110),
  age_band_of_casualty  NUMBER(2),
  severity_code         NUMBER(1)    NOT NULL CONSTRAINT fk_cas_severity REFERENCES severity_levels(severity_code),
  casualty_type         NUMBER(3),
  pedestrian_location   NUMBER(2),
  pedestrian_movement   NUMBER(2),
  car_passenger         NUMBER(1),
  bus_passenger         NUMBER(1),
  casualty_imd_decile   NUMBER(2),
  created_by            VARCHAR2(30),
  created_at            TIMESTAMP DEFAULT SYSTIMESTAMP,
  updated_by            VARCHAR2(30),
  updated_at            TIMESTAMP,
  CONSTRAINT uq_cas_coll_ref UNIQUE (collision_index, casualty_reference),
  CONSTRAINT fk_cas_vehicle FOREIGN KEY (collision_index, vehicle_reference)
             REFERENCES vehicles(collision_index, vehicle_reference)
);
CREATE INDEX ix_cas_severity ON casualties(severity_code);
CREATE INDEX ix_cas_vehicle  ON casualties(collision_index, vehicle_reference);

-- ---------- 4. ETL (BIG DATA PIPELINE) ---------------------------------
CREATE TABLE etl_runs (
  run_id         NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_etl_runs PRIMARY KEY,
  source_table   VARCHAR2(30) NOT NULL,
  run_by         VARCHAR2(30) NOT NULL,
  started_at     TIMESTAMP    DEFAULT SYSTIMESTAMP NOT NULL,
  finished_at    TIMESTAMP,
  rows_read      NUMBER DEFAULT 0 NOT NULL,
  rows_loaded    NUMBER DEFAULT 0 NOT NULL,
  rows_rejected  NUMBER DEFAULT 0 NOT NULL,
  rows_cleaned   NUMBER DEFAULT 0 NOT NULL,
  status         VARCHAR2(12) DEFAULT 'RUNNING' NOT NULL
                 CONSTRAINT ck_etl_runs_status CHECK (status IN ('RUNNING','COMPLETED','FAILED'))
);

CREATE TABLE etl_rejects (                                                     -- Rule 7
  reject_id      NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_etl_rejects PRIMARY KEY,
  run_id         NUMBER       NOT NULL CONSTRAINT fk_etl_rejects_run REFERENCES etl_runs(run_id),
  source_table   VARCHAR2(30) NOT NULL,
  source_line    NUMBER,
  source_key     VARCHAR2(60),
  action_taken   VARCHAR2(10) NOT NULL CONSTRAINT ck_etl_rejects_action CHECK (action_taken IN ('REJECTED','CLEANED','FLAGGED')),
  reason_code    VARCHAR2(40) NOT NULL,
  reason_text    VARCHAR2(400) NOT NULL,
  raw_record     VARCHAR2(4000),
  logged_at      TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL
);
CREATE INDEX ix_etl_rejects_run ON etl_rejects(run_id, reason_code);

-- ---------- 5. AUDIT TRAIL (immutable, see trg_audit_log_immutable) ----
CREATE TABLE audit_log (                                                       -- Rule 8
  audit_id      NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_audit_log PRIMARY KEY,
  event_time    TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
  actor         VARCHAR2(30)  NOT NULL,
  actor_role    VARCHAR2(30),
  action        VARCHAR2(30)  NOT NULL,
  object_name   VARCHAR2(30)  NOT NULL,
  object_key    VARCHAR2(60),
  old_values    VARCHAR2(4000),
  new_values    VARCHAR2(4000),
  details       VARCHAR2(1000),
  db_user       VARCHAR2(30)  DEFAULT USER NOT NULL,
  client_host   VARCHAR2(100) DEFAULT SYS_CONTEXT('USERENV','HOST')
);
CREATE INDEX ix_audit_obj   ON audit_log(object_name, object_key);
CREATE INDEX ix_audit_actor ON audit_log(actor, event_time);

-- ---------- 6. PREDICTION, ALERTS, CHATBOT -----------------------------
CREATE TABLE model_evaluations (
  eval_id       NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_model_eval PRIMARY KEY,
  model_name    VARCHAR2(60)  NOT NULL,
  target_metric VARCHAR2(40)  NOT NULL,
  test_period   VARCHAR2(60)  NOT NULL,
  mae           NUMBER(10,3)  NOT NULL CONSTRAINT ck_model_eval_mae  CHECK (mae  >= 0),
  rmse          NUMBER(10,3)  NOT NULL CONSTRAINT ck_model_eval_rmse CHECK (rmse >= 0),
  mape_pct      NUMBER(10,3),
  is_selected   CHAR(1)       DEFAULT 'N' NOT NULL CONSTRAINT ck_model_eval_sel CHECK (is_selected IN ('Y','N')),
  created_by    VARCHAR2(30),
  created_at    TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL
);

CREATE TABLE predictions (
  prediction_id      NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_predictions PRIMARY KEY,
  police_force_code  NUMBER(3)    NOT NULL CONSTRAINT fk_pred_force REFERENCES police_forces(police_force_code),
  target_metric      VARCHAR2(40) DEFAULT 'WEEKLY_COLLISIONS' NOT NULL,
  period_start       DATE         NOT NULL,
  period_end         DATE         NOT NULL,
  model_name         VARCHAR2(60) NOT NULL,
  predicted_value    NUMBER(10,2) NOT NULL CONSTRAINT ck_pred_value CHECK (predicted_value >= 0),
  threshold_value    NUMBER(10,2),
  exceeds_threshold  CHAR(1)      CONSTRAINT ck_pred_exceeds CHECK (exceeds_threshold IN ('Y','N')),
  created_by         VARCHAR2(30),
  created_at         TIMESTAMP    DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT ck_pred_period CHECK (period_end >= period_start),
  CONSTRAINT uq_pred UNIQUE (police_force_code, target_metric, period_start, model_name)
);

CREATE TABLE risk_alerts (
  alert_id          NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_risk_alerts PRIMARY KEY,
  alert_type        VARCHAR2(30)  NOT NULL CONSTRAINT ck_alert_type
                    CHECK (alert_type IN ('PREDICTION_THRESHOLD','FATAL_CASUALTY','ETL_REJECT_RATE','ACCOUNT_LOCKED')),
  alert_level       VARCHAR2(10)  NOT NULL CONSTRAINT ck_alert_level CHECK (alert_level IN ('INFO','WARNING','CRITICAL')),
  police_force_code NUMBER(3)     CONSTRAINT fk_alert_force REFERENCES police_forces(police_force_code),
  reference_key     VARCHAR2(60),
  message           VARCHAR2(500) NOT NULL,
  status            VARCHAR2(12)  DEFAULT 'OPEN' NOT NULL CONSTRAINT ck_alert_status CHECK (status IN ('OPEN','ACKNOWLEDGED')),
  created_at        TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
  acknowledged_by   VARCHAR2(30),
  acknowledged_at   TIMESTAMP
);

CREATE TABLE chat_log (
  chat_id        NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_chat_log PRIMARY KEY,
  username       VARCHAR2(30)   NOT NULL,
  question       VARCHAR2(1000) NOT NULL,
  generated_sql  VARCHAR2(4000),
  answer         VARCHAR2(4000),
  status         VARCHAR2(12)   NOT NULL CONSTRAINT ck_chat_status CHECK (status IN ('ANSWERED','NO_DATA','BLOCKED','ERROR')),
  asked_at       TIMESTAMP      DEFAULT SYSTIMESTAMP NOT NULL
);
