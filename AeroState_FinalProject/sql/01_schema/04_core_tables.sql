-- =====================================================================
-- AeroState: 04_core_tables.sql
-- Run as AEROSTATE (check: SELECT USER FROM dual;)
-- Needs 01_reference_tables.sql already run (ROLES, CARRIERS, AIRPORTS,
-- ROUTES, USERS exist).
-- =====================================================================

-- ---------- CANCEL_CODES ----------
CREATE TABLE cancel_codes (
  code         CHAR(1)      NOT NULL,
  description  VARCHAR2(60) NOT NULL,
  CONSTRAINT pk_cancel_codes PRIMARY KEY (code)
);

INSERT INTO cancel_codes VALUES ('A', 'Carrier');
INSERT INTO cancel_codes VALUES ('B', 'Weather');
INSERT INTO cancel_codes VALUES ('C', 'National Air System');
INSERT INTO cancel_codes VALUES ('D', 'Security');

-- ---------- LOAD_REPORT ----------
CREATE TABLE load_report (
  load_id        NUMBER GENERATED ALWAYS AS IDENTITY,
  source_file    VARCHAR2(100) NOT NULL,
  started_at     DATE          DEFAULT SYSDATE NOT NULL,
  finished_at    DATE,
  rows_read      NUMBER(9)     DEFAULT 0 NOT NULL,
  rows_loaded    NUMBER(9)     DEFAULT 0 NOT NULL,
  rows_rejected  NUMBER(9)     DEFAULT 0 NOT NULL,
  run_by         VARCHAR2(30),
  CONSTRAINT pk_load_report PRIMARY KEY (load_id)
);

-- ---------- FLIGHTS ----------
CREATE TABLE flights (
  flight_id      NUMBER GENERATED ALWAYS AS IDENTITY,
  carrier_code   VARCHAR2(3)  NOT NULL,
  flight_number  NUMBER(5)    NOT NULL,
  flight_date    DATE         NOT NULL,
  route_id       NUMBER       NOT NULL,
  crs_dep_time   CHAR(4)      NOT NULL,   -- scheduled departure, HHMM
  dep_time       CHAR(4),                 -- actual departure, HHMM (NULL if cancelled)
  crs_arr_time   CHAR(4)      NOT NULL,
  arr_time       CHAR(4),
  crs_dep_hour   NUMBER(2),               -- 0-23, filled by trigger
  dep_delay      NUMBER(5),               -- minutes, negative = early
  arr_delay      NUMBER(5),
  cancelled      CHAR(1)      DEFAULT 'N' NOT NULL,
  cancel_code    CHAR(1),
  diverted       CHAR(1)      DEFAULT 'N' NOT NULL,
  delay_category VARCHAR2(10),            -- filled by trigger
  is_outlier     CHAR(1)      DEFAULT 'N' NOT NULL,
  data_note      VARCHAR2(100),
  stg_id         NUMBER,                  -- link back to STG_FLIGHTS
  CONSTRAINT pk_flights        PRIMARY KEY (flight_id),
  CONSTRAINT fk_fl_carrier     FOREIGN KEY (carrier_code) REFERENCES carriers (carrier_code),
  CONSTRAINT fk_fl_route       FOREIGN KEY (route_id)     REFERENCES routes (route_id),
  CONSTRAINT fk_fl_cancel      FOREIGN KEY (cancel_code)  REFERENCES cancel_codes (code),
  CONSTRAINT uq_flight         UNIQUE (carrier_code, flight_number, flight_date, route_id, crs_dep_time),
  CONSTRAINT ck_fl_cancelled   CHECK (cancelled IN ('Y','N')),
  CONSTRAINT ck_fl_diverted    CHECK (diverted  IN ('Y','N')),
  CONSTRAINT ck_fl_outlier     CHECK (is_outlier IN ('Y','N')),
  CONSTRAINT ck_fl_cancelcode  CHECK ((cancelled = 'Y' AND cancel_code IS NOT NULL)
                                   OR (cancelled = 'N' AND cancel_code IS NULL)),
  CONSTRAINT ck_fl_category    CHECK (delay_category IN ('ON_TIME','DELAYED','SEVERE','CANCELLED','DIVERTED'))
);

CREATE INDEX ix_fl_route_date ON flights (route_id, flight_date);
CREATE INDEX ix_fl_date       ON flights (flight_date);

-- ---------- FLIGHT_DELAY_CAUSES ----------
CREATE TABLE flight_delay_causes (
  flight_id           NUMBER NOT NULL,
  carrier_delay       NUMBER(5) DEFAULT 0 NOT NULL,
  weather_delay       NUMBER(5) DEFAULT 0 NOT NULL,
  nas_delay           NUMBER(5) DEFAULT 0 NOT NULL,
  security_delay      NUMBER(5) DEFAULT 0 NOT NULL,
  late_aircraft_delay NUMBER(5) DEFAULT 0 NOT NULL,
  CONSTRAINT pk_fdc        PRIMARY KEY (flight_id),
  CONSTRAINT fk_fdc_flight FOREIGN KEY (flight_id) REFERENCES flights (flight_id),
  CONSTRAINT ck_fdc_pos    CHECK (carrier_delay >= 0 AND weather_delay >= 0 AND nas_delay >= 0
                              AND security_delay >= 0 AND late_aircraft_delay >= 0)
);

-- ---------- REJECTED_ROWS ----------
CREATE TABLE rejected_rows (
  reject_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  load_id      NUMBER        NOT NULL,
  stg_id       NUMBER,
  reason_code  VARCHAR2(30)  NOT NULL,
  reason_text  VARCHAR2(400) NOT NULL,
  raw_line     VARCHAR2(1000),
  rejected_at  DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT pk_rejected   PRIMARY KEY (reject_id),
  CONSTRAINT fk_rej_load   FOREIGN KEY (load_id) REFERENCES load_report (load_id)
);

-- ---------- RISK_THRESHOLDS ----------
CREATE TABLE risk_thresholds (
  threshold_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  route_id        NUMBER        NOT NULL,
  max_delay_rate  NUMBER(5,2)   NOT NULL,   -- percent of flights delayed
  window_size     NUMBER(4)     DEFAULT 50 NOT NULL,   -- last N flights
  set_by          NUMBER        NOT NULL,
  updated_at      DATE          DEFAULT SYSDATE NOT NULL,
  CONSTRAINT pk_thresholds   PRIMARY KEY (threshold_id),
  CONSTRAINT uq_thr_route    UNIQUE (route_id),
  CONSTRAINT fk_thr_route    FOREIGN KEY (route_id) REFERENCES routes (route_id),
  CONSTRAINT fk_thr_user     FOREIGN KEY (set_by)   REFERENCES users (user_id),
  CONSTRAINT ck_thr_rate     CHECK (max_delay_rate BETWEEN 0 AND 100),
  CONSTRAINT ck_thr_window   CHECK (window_size BETWEEN 5 AND 1000)
);

-- ---------- ALERTS ----------
CREATE TABLE alerts (
  alert_id     NUMBER GENERATED ALWAYS AS IDENTITY,
  route_id     NUMBER        NOT NULL,
  delay_rate   NUMBER(5,2)   NOT NULL,
  window_size  NUMBER(4)     NOT NULL,
  status       VARCHAR2(10)  DEFAULT 'OPEN' NOT NULL,
  created_at   DATE          DEFAULT SYSDATE NOT NULL,
  closed_by    NUMBER,
  closed_at    DATE,
  action_note  VARCHAR2(500),
  CONSTRAINT pk_alerts      PRIMARY KEY (alert_id),
  CONSTRAINT fk_alert_route FOREIGN KEY (route_id)  REFERENCES routes (route_id),
  CONSTRAINT fk_alert_user  FOREIGN KEY (closed_by) REFERENCES users (user_id),
  CONSTRAINT ck_alert_stat  CHECK (status IN ('OPEN','CLOSED')),
  CONSTRAINT ck_alert_close CHECK (status = 'OPEN'
                               OR (closed_by IS NOT NULL AND closed_at IS NOT NULL AND action_note IS NOT NULL))
);

CREATE INDEX ix_alert_status ON alerts (status, route_id);

-- ---------- AUDIT_LOG ----------
CREATE TABLE audit_log (
  log_id      NUMBER GENERATED ALWAYS AS IDENTITY,
  table_name  VARCHAR2(30)   NOT NULL,
  action      VARCHAR2(10)   NOT NULL,
  record_key  VARCHAR2(60),
  old_value   VARCHAR2(1000),
  new_value   VARCHAR2(1000),
  changed_by  VARCHAR2(30)   NOT NULL,
  changed_at  TIMESTAMP      DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_audit   PRIMARY KEY (log_id),
  CONSTRAINT ck_audit_a CHECK (action IN ('INSERT','UPDATE','DELETE'))
);

-- ---------- ROUTE_DAILY_STATS ----------
CREATE TABLE route_daily_stats (
  route_id           NUMBER NOT NULL,
  stat_date          DATE   NOT NULL,
  flights            NUMBER(6) DEFAULT 0 NOT NULL,
  delayed_flights    NUMBER(6) DEFAULT 0 NOT NULL,
  cancelled_flights  NUMBER(6) DEFAULT 0 NOT NULL,
  total_arr_delay    NUMBER(9) DEFAULT 0 NOT NULL,
  CONSTRAINT pk_rds        PRIMARY KEY (route_id, stat_date),
  CONSTRAINT fk_rds_route  FOREIGN KEY (route_id) REFERENCES routes (route_id)
);

-- ---------- DELAY_FORECAST ----------
CREATE TABLE delay_forecast (
  forecast_id     NUMBER GENERATED ALWAYS AS IDENTITY,
  route_id        NUMBER,                      -- NULL = whole network
  forecast_date   DATE         NOT NULL,
  method          VARCHAR2(30) NOT NULL,       -- MOVING_AVG or DAY_OF_WEEK
  predicted_rate  NUMBER(5,2)  NOT NULL,
  actual_rate     NUMBER(5,2),
  created_at      DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT pk_forecast    PRIMARY KEY (forecast_id),
  CONSTRAINT fk_fc_route    FOREIGN KEY (route_id) REFERENCES routes (route_id),
  CONSTRAINT ck_fc_method   CHECK (method IN ('MOVING_AVG','DAY_OF_WEEK'))
);

-- ---------- PASSENGER_NOTIFICATIONS ----------
CREATE TABLE passenger_notifications (
  notification_id  NUMBER GENERATED ALWAYS AS IDENTITY,
  flight_id        NUMBER        NOT NULL,
  message          VARCHAR2(300) NOT NULL,
  logged_by        NUMBER        NOT NULL,
  logged_at        DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT pk_notif        PRIMARY KEY (notification_id),
  CONSTRAINT fk_notif_flight FOREIGN KEY (flight_id) REFERENCES flights (flight_id),
  CONSTRAINT fk_notif_user   FOREIGN KEY (logged_by) REFERENCES users (user_id)
);

COMMIT;

-- ---------- Check: should list 16 project tables ----------
SELECT table_name FROM user_tables ORDER BY table_name;
