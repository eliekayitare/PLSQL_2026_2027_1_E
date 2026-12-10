-- =====================================================================
-- SLLPAS - Smart Lost Luggage Pattern Analysis System
-- 01_schema.sql : 19 tables, named constraints, reference data, demo users
--
-- Run as SLLPAS (NOT lecturer_docker, NOT SYS). Oracle 12c+ / XE 21c.
-- Constraint names: pk_ = primary key, fk_ = foreign key,
--                   uq_ = unique,      ck_ = check rule.
--AUTHOR: Benitha SINGIZWA || ID: 27908
-- =====================================================================

-- ---------- 1. ROLES ----------
CREATE TABLE roles (
  role_id     NUMBER(2)     NOT NULL,
  role_name   VARCHAR2(30)  NOT NULL,
  description VARCHAR2(200),
  CONSTRAINT pk_roles      PRIMARY KEY (role_id),
  CONSTRAINT uq_roles_name UNIQUE (role_name)
);

-- ---------- 2. ROLE PERMISSIONS (which role may do which action) ----------
CREATE TABLE role_permissions (
  role_id     NUMBER(2)    NOT NULL,
  action_code VARCHAR2(30) NOT NULL,
  CONSTRAINT pk_role_permissions PRIMARY KEY (role_id, action_code),
  CONSTRAINT fk_roleperm_role    FOREIGN KEY (role_id) REFERENCES roles(role_id)
);

-- ---------- 3. APP USERS ----------
CREATE TABLE app_users (
  user_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  username   VARCHAR2(50)  NOT NULL,
  full_name  VARCHAR2(100) NOT NULL,
  email      VARCHAR2(120) NOT NULL,
  role_id    NUMBER(2)     NOT NULL,
  is_active  CHAR(1)       DEFAULT 'Y' NOT NULL,
  created_at TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_app_users      PRIMARY KEY (user_id),
  CONSTRAINT uq_users_username UNIQUE (username),
  CONSTRAINT uq_users_email    UNIQUE (email),
  CONSTRAINT fk_users_role     FOREIGN KEY (role_id) REFERENCES roles(role_id),
  CONSTRAINT ck_users_active   CHECK (is_active IN ('Y','N')),
  CONSTRAINT ck_users_email    CHECK (email LIKE '%_@_%.__%')
);

-- ---------- 4-9. REFERENCE TABLES ----------
CREATE TABLE airports (
  airport_code VARCHAR2(4)   NOT NULL,
  airport_name VARCHAR2(150) NOT NULL,
  city         VARCHAR2(80),
  state_code   VARCHAR2(2),
  CONSTRAINT pk_airports PRIMARY KEY (airport_code)
);

CREATE TABLE airlines (
  airline_id   NUMBER GENERATED ALWAYS AS IDENTITY,
  airline_name VARCHAR2(120) NOT NULL,
  CONSTRAINT pk_airlines      PRIMARY KEY (airline_id),
  CONSTRAINT uq_airlines_name UNIQUE (airline_name)
);

CREATE TABLE claim_types (
  type_id   NUMBER GENERATED ALWAYS AS IDENTITY,
  type_name VARCHAR2(80) NOT NULL,
  CONSTRAINT pk_claim_types PRIMARY KEY (type_id),
  CONSTRAINT uq_types_name  UNIQUE (type_name)
);

CREATE TABLE claim_sites (
  site_id   NUMBER GENERATED ALWAYS AS IDENTITY,
  site_name VARCHAR2(80) NOT NULL,
  CONSTRAINT pk_claim_sites PRIMARY KEY (site_id),
  CONSTRAINT uq_sites_name  UNIQUE (site_name)
);

CREATE TABLE item_categories (
  item_cat_id NUMBER GENERATED ALWAYS AS IDENTITY,
  item_name   VARCHAR2(120) NOT NULL,
  CONSTRAINT pk_item_categories PRIMARY KEY (item_cat_id),
  CONSTRAINT uq_items_name      UNIQUE (item_name)
);

CREATE TABLE claim_statuses (
  status_id   NUMBER(2)    NOT NULL,
  status_name VARCHAR2(40) NOT NULL,
  is_final    CHAR(1)      DEFAULT 'N' NOT NULL,
  CONSTRAINT pk_claim_statuses  PRIMARY KEY (status_id),
  CONSTRAINT uq_statuses_name   UNIQUE (status_name),
  CONSTRAINT ck_statuses_final  CHECK (is_final IN ('Y','N'))
);

-- ---------- 10. CLAIMS (main table) ----------
CREATE TABLE claims (
  claim_id         NUMBER GENERATED ALWAYS AS IDENTITY,
  claim_number     VARCHAR2(30)  NOT NULL,
  received_date    DATE          NOT NULL,
  incident_date    DATE          NOT NULL,
  airport_code     VARCHAR2(4)   NOT NULL,
  airline_id       NUMBER,
  type_id          NUMBER,
  site_id          NUMBER,
  item_cat_id      NUMBER,
  claim_amount     NUMBER(12,2),            -- NULL = amount unknown (only allowed for TSA file rows)
  close_amount     NUMBER(12,2),
  status_id        NUMBER(2)     NOT NULL,
  disposition      VARCHAR2(40),
  passenger_id     NUMBER,
  assigned_officer NUMBER,
  needs_manager_ok CHAR(1)       DEFAULT 'N' NOT NULL,
  closed_date      DATE,
  days_to_close    NUMBER(6),
  source           VARCHAR2(10)  DEFAULT 'TSA_FILE' NOT NULL,
  created_at       TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_claims            PRIMARY KEY (claim_id),
  CONSTRAINT uq_claims_number     UNIQUE (claim_number),
  CONSTRAINT fk_claims_airport    FOREIGN KEY (airport_code)     REFERENCES airports(airport_code),
  CONSTRAINT fk_claims_airline    FOREIGN KEY (airline_id)       REFERENCES airlines(airline_id),
  CONSTRAINT fk_claims_type       FOREIGN KEY (type_id)          REFERENCES claim_types(type_id),
  CONSTRAINT fk_claims_site       FOREIGN KEY (site_id)          REFERENCES claim_sites(site_id),
  CONSTRAINT fk_claims_item       FOREIGN KEY (item_cat_id)      REFERENCES item_categories(item_cat_id),
  CONSTRAINT fk_claims_status     FOREIGN KEY (status_id)        REFERENCES claim_statuses(status_id),
  CONSTRAINT fk_claims_passenger  FOREIGN KEY (passenger_id)     REFERENCES app_users(user_id),
  CONSTRAINT fk_claims_officer    FOREIGN KEY (assigned_officer) REFERENCES app_users(user_id),
  CONSTRAINT ck_claims_amount     CHECK (claim_amount IS NULL OR claim_amount > 0),
  CONSTRAINT ck_claims_app_amount CHECK (source = 'TSA_FILE' OR claim_amount IS NOT NULL),
  CONSTRAINT ck_claims_close_amt  CHECK (close_amount IS NULL OR close_amount >= 0),
  CONSTRAINT ck_claims_close_le   CHECK (close_amount IS NULL OR close_amount <= claim_amount),
  CONSTRAINT ck_claims_dates      CHECK (incident_date <= received_date),
  CONSTRAINT ck_claims_mgr_flag   CHECK (needs_manager_ok IN ('Y','N')),
  CONSTRAINT ck_claims_source     CHECK (source IN ('TSA_FILE','APP'))
);
CREATE INDEX ix_claims_airport ON claims (airport_code, received_date);
CREATE INDEX ix_claims_airline ON claims (airline_id);
CREATE INDEX ix_claims_status  ON claims (status_id);

-- ---------- 11. CLAIM NOTES ----------
CREATE TABLE claim_notes (
  note_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  claim_id   NUMBER         NOT NULL,
  author_id  NUMBER         NOT NULL,
  note_text  VARCHAR2(1000) NOT NULL,
  created_at TIMESTAMP      DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_claim_notes   PRIMARY KEY (note_id),
  CONSTRAINT fk_notes_claim   FOREIGN KEY (claim_id)  REFERENCES claims(claim_id),
  CONSTRAINT fk_notes_author  FOREIGN KEY (author_id) REFERENCES app_users(user_id)
);

-- ---------- 12. AUDIT LOG (who, what, when) ----------
-- changed_by = the APPLICATION user (e.g. officer_one); db_user = the Oracle login.
CREATE TABLE audit_log (
  audit_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  changed_at  TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
  changed_by  VARCHAR2(100) NOT NULL,
  db_user     VARCHAR2(100) NOT NULL,
  action_type VARCHAR2(20)  NOT NULL,
  table_name  VARCHAR2(40)  NOT NULL,
  record_id   VARCHAR2(40),
  column_name VARCHAR2(40),
  old_value   VARCHAR2(400),
  new_value   VARCHAR2(400),
  reason      VARCHAR2(400),
  CONSTRAINT pk_audit_log   PRIMARY KEY (audit_id),
  CONSTRAINT ck_audit_action CHECK (action_type IN
    ('INSERT','UPDATE','DELETE','APPROVE','DENY','SETTLE','CLOSE','REOPEN','ASSIGN','LOAD','ADMIN'))
);
CREATE INDEX ix_audit_record ON audit_log (table_name, record_id);
CREATE INDEX ix_audit_when   ON audit_log (changed_at);

-- ---------- 13. ALERTS ----------
CREATE TABLE alerts (
  alert_id     NUMBER GENERATED ALWAYS AS IDENTITY,
  alert_type   VARCHAR2(30)  NOT NULL,
  airport_code VARCHAR2(4),
  claim_id     NUMBER,
  message      VARCHAR2(400) NOT NULL,
  severity     VARCHAR2(10)  DEFAULT 'MEDIUM' NOT NULL,
  is_read      CHAR(1)       DEFAULT 'N' NOT NULL,
  created_at   TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_alerts         PRIMARY KEY (alert_id),
  CONSTRAINT fk_alerts_airport FOREIGN KEY (airport_code) REFERENCES airports(airport_code),
  CONSTRAINT fk_alerts_claim   FOREIGN KEY (claim_id)     REFERENCES claims(claim_id),
  CONSTRAINT ck_alerts_sev     CHECK (severity IN ('LOW','MEDIUM','HIGH')),
  CONSTRAINT ck_alerts_read    CHECK (is_read IN ('Y','N')),
  CONSTRAINT ck_alerts_type    CHECK (alert_type IN ('HOTSPOT','FORECAST','HIGH_VALUE','WORKLOAD','RULE'))
);

-- ---------- 14. LOAD LOG (report of what was loaded / rejected) ----------
CREATE TABLE load_log (
  load_id       NUMBER GENERATED ALWAYS AS IDENTITY,
  started_at    TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  finished_at   TIMESTAMP,
  loaded_by     VARCHAR2(100),
  rows_staged   NUMBER DEFAULT 0,
  rows_loaded   NUMBER DEFAULT 0,
  rows_rejected NUMBER DEFAULT 0,
  rows_fixed    NUMBER DEFAULT 0,
  rows_no_amount NUMBER DEFAULT 0,
  status        VARCHAR2(15) DEFAULT 'RUNNING' NOT NULL,
  CONSTRAINT pk_load_log    PRIMARY KEY (load_id),
  CONSTRAINT ck_load_status CHECK (status IN ('RUNNING','DONE','FAILED'))
);

-- ---------- 15. REJECTED ROWS (bad data is kept, with the reason) ----------
CREATE TABLE rejected_claims (
  reject_id     NUMBER GENERATED ALWAYS AS IDENTITY,
  load_id       NUMBER,
  src_line_no   NUMBER,
  claim_number  VARCHAR2(60),
  raw_row       VARCHAR2(2000),
  reject_reason VARCHAR2(300) NOT NULL,
  rejected_at   TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_rejected_claims PRIMARY KEY (reject_id),
  CONSTRAINT fk_rejected_load   FOREIGN KEY (load_id) REFERENCES load_log(load_id)
);
CREATE INDEX ix_rejected_load ON rejected_claims (load_id);

-- ---------- 16. MONTHLY STATS (input for the prediction) ----------
CREATE TABLE monthly_claim_stats (
  airport_code  VARCHAR2(4)  NOT NULL,
  month_start   DATE         NOT NULL,
  claim_count   NUMBER       NOT NULL,
  total_claimed NUMBER(14,2),
  CONSTRAINT pk_monthly_stats   PRIMARY KEY (airport_code, month_start),
  CONSTRAINT fk_monthly_airport FOREIGN KEY (airport_code) REFERENCES airports(airport_code)
);

-- ---------- 17. PREDICTIONS ----------
CREATE TABLE predictions (
  prediction_id   NUMBER GENERATED ALWAYS AS IDENTITY,
  airport_code    VARCHAR2(4)  NOT NULL,
  target_month    DATE         NOT NULL,
  method          VARCHAR2(20) NOT NULL,
  predicted_count NUMBER(10,2) NOT NULL,
  created_at      TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_predictions    PRIMARY KEY (prediction_id),
  CONSTRAINT uq_predictions    UNIQUE (airport_code, target_month, method),
  CONSTRAINT fk_pred_airport   FOREIGN KEY (airport_code) REFERENCES airports(airport_code),
  CONSTRAINT ck_pred_method    CHECK (method IN ('MOVING_AVG','LINEAR_REG'))
);

-- ---------- 18. PREDICTION EVALUATION (which method is better) ----------
CREATE TABLE prediction_eval (
  eval_id     NUMBER GENERATED ALWAYS AS IDENTITY,
  airport_code VARCHAR2(4),            -- NULL = all airports together
  method      VARCHAR2(20) NOT NULL,
  test_months NUMBER(3)    NOT NULL,
  mae         NUMBER(10,2) NOT NULL,   -- mean absolute error, in claims per month
  created_at  TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_prediction_eval PRIMARY KEY (eval_id),
  CONSTRAINT fk_eval_airport    FOREIGN KEY (airport_code) REFERENCES airports(airport_code),
  CONSTRAINT ck_eval_method     CHECK (method IN ('MOVING_AVG','LINEAR_REG'))
);

-- ---------- 19. AI QUESTION LOG ----------
CREATE TABLE ai_query_log (
  query_id  NUMBER GENERATED ALWAYS AS IDENTITY,
  user_id   NUMBER,
  question  VARCHAR2(1000) NOT NULL,
  answer    CLOB,
  asked_at  TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_ai_query_log PRIMARY KEY (query_id),
  CONSTRAINT fk_ai_user      FOREIGN KEY (user_id) REFERENCES app_users(user_id)
);

-- =====================================================================
-- Reference data
-- =====================================================================
INSERT INTO roles VALUES (1,'ADMIN','Manages users, loads data, reopens claims');
INSERT INTO roles VALUES (2,'OFFICER','Reviews and decides claims');
INSERT INTO roles VALUES (3,'MANAGER','Analytics, forecasts, approves large settlements');
INSERT INTO roles VALUES (4,'PASSENGER','Files and tracks own claims');

-- What each role may do (every action calls pkg_security.check_access)
INSERT INTO role_permissions VALUES (1,'LOAD_DATA');
INSERT INTO role_permissions VALUES (1,'MANAGE_USERS');
INSERT INTO role_permissions VALUES (1,'REOPEN_CLAIM');
INSERT INTO role_permissions VALUES (1,'VIEW_ANALYTICS');
INSERT INTO role_permissions VALUES (1,'RUN_FORECAST');
INSERT INTO role_permissions VALUES (1,'ASK_AI');
INSERT INTO role_permissions VALUES (2,'DECIDE_CLAIM');
INSERT INTO role_permissions VALUES (2,'ADD_NOTE');
INSERT INTO role_permissions VALUES (2,'VIEW_ANALYTICS');
INSERT INTO role_permissions VALUES (2,'ASK_AI');
INSERT INTO role_permissions VALUES (3,'APPROVE_LARGE');
INSERT INTO role_permissions VALUES (3,'VIEW_ANALYTICS');
INSERT INTO role_permissions VALUES (3,'RUN_FORECAST');
INSERT INTO role_permissions VALUES (3,'ASK_AI');
INSERT INTO role_permissions VALUES (4,'SUBMIT_CLAIM');
INSERT INTO role_permissions VALUES (4,'VIEW_OWN_CLAIMS');
INSERT INTO role_permissions VALUES (4,'ASK_AI');

INSERT INTO claim_statuses VALUES (1,'Received','N');
INSERT INTO claim_statuses VALUES (2,'In review','N');
INSERT INTO claim_statuses VALUES (3,'Approved','Y');
INSERT INTO claim_statuses VALUES (4,'Settled','Y');
INSERT INTO claim_statuses VALUES (5,'Denied','Y');
INSERT INTO claim_statuses VALUES (6,'Canceled','Y');
INSERT INTO claim_statuses VALUES (7,'Insufficient information','Y');
INSERT INTO claim_statuses VALUES (8,'Closed as contractor claim','Y');
INSERT INTO claim_statuses VALUES (9,'Unknown','N');

-- Demo users. user_id 1 is the admin. CHANGE the names/emails if you like.
INSERT INTO app_users (username, full_name, email, role_id) VALUES ('admin',        'System Admin',     'admin@example.com',        1);
INSERT INTO app_users (username, full_name, email, role_id) VALUES ('officer_one',  'Officer One',      'officer1@example.com',     2);
INSERT INTO app_users (username, full_name, email, role_id) VALUES ('officer_two',  'Officer Two',      'officer2@example.com',     2);
INSERT INTO app_users (username, full_name, email, role_id) VALUES ('manager_one',  'Manager One',      'manager1@example.com',     3);
INSERT INTO app_users (username, full_name, email, role_id) VALUES ('passenger_one','Passenger One',     'passenger1@example.com',   4);
INSERT INTO app_users (username, full_name, email, role_id) VALUES ('passenger_two','Passenger Two',     'passenger2@example.com',   4);
INSERT INTO app_users (username, full_name, email, role_id, is_active)
       VALUES ('officer_gone','Inactive Officer','officer3@example.com', 2, 'N');   -- for the "inactive account" demo
COMMIT;
