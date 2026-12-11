-- Preparedness tables, users, permissions, rule constants, access checks, and triggers
-- (run as EQ_APP after the data load completes).
--
-- Error codes:
--   -20001 account inactive          -20011 R1 magnitude out of range
--   -20002 role not allowed          -20012 R1 depth out of range
--   -20003 user does not exist       -20013 R1 coordinates out of range
--   -20020 record not found          -20014 R4 threshold out of range
--   -20021 wrong state for action    -20015 R5 reviewed event is locked
--   -20022 invalid input value       -20016 R6 completion note missing
--   -20023 cannot deactivate self    -20017 R6 due date in the past
--   -20024 event id already exists   -20018 watch-list limit reached
--                                    -20019 region already watched

-- 1. Preparedness tables
CREATE TABLE preparedness_actions (
    action_id    NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_prep_actions PRIMARY KEY,
    risk_level   VARCHAR2(10)  NOT NULL
                 CONSTRAINT ck_action_level CHECK (risk_level IN ('LOW','MEDIUM','HIGH','CRITICAL')),
    action_text  VARCHAR2(300) NOT NULL,
    priority     NUMBER(1)     NOT NULL CONSTRAINT ck_action_priority CHECK (priority BETWEEN 1 AND 5),
    due_in_days  NUMBER(4)     DEFAULT 90 NOT NULL CONSTRAINT ck_action_due CHECK (due_in_days > 0)
);

CREATE TABLE region_risk (
    region_id          NUMBER CONSTRAINT pk_region_risk PRIMARY KEY
                       CONSTRAINT fk_risk_region REFERENCES regions(region_id),
    damaging_events    NUMBER       NOT NULL,
    damaging_per_year  NUMBER(8,2)  NOT NULL,
    max_magnitude      NUMBER(4,2),
    shallow_share_pct  NUMBER(5,2),
    risk_score         NUMBER(8,2)  NOT NULL,
    risk_level         VARCHAR2(10) NOT NULL
                       CONSTRAINT ck_risk_level CHECK (risk_level IN ('LOW','MEDIUM','HIGH','CRITICAL')),
    computed_at        TIMESTAMP    DEFAULT SYSTIMESTAMP NOT NULL
);

CREATE TABLE preparedness_plans (
    plan_id          NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_prep_plans PRIMARY KEY,
    region_id        NUMBER NOT NULL CONSTRAINT fk_plan_region REFERENCES regions(region_id),
    action_id        NUMBER NOT NULL CONSTRAINT fk_plan_action REFERENCES preparedness_actions(action_id),
    risk_level       VARCHAR2(10) NOT NULL,
    status           VARCHAR2(15) DEFAULT 'OPEN' NOT NULL
                     CONSTRAINT ck_plan_status CHECK (status IN ('OPEN','IN_PROGRESS','COMPLETED')),
    assigned_to      NUMBER CONSTRAINT fk_plan_user REFERENCES app_users(user_id),
    due_date         DATE NOT NULL,
    completion_note  VARCHAR2(500),
    completed_at     TIMESTAMP,
    created_at       TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT uq_plan_region_action UNIQUE (region_id, action_id)
);

-- 2. Reference data: actions, permissions, users
INSERT INTO preparedness_actions (risk_level, action_text, priority, due_in_days)
VALUES ('MEDIUM',   'Update emergency contact lists and run public awareness messages', 3, 180);
INSERT INTO preparedness_actions (risk_level, action_text, priority, due_in_days)
VALUES ('HIGH',     'Inspect schools and hospitals for seismic safety', 2, 90);
INSERT INTO preparedness_actions (risk_level, action_text, priority, due_in_days)
VALUES ('HIGH',     'Stock emergency supplies: water, first aid, shelter kits', 2, 60);
INSERT INTO preparedness_actions (risk_level, action_text, priority, due_in_days)
VALUES ('CRITICAL', 'Run community evacuation drills', 1, 30);
INSERT INTO preparedness_actions (risk_level, action_text, priority, due_in_days)
VALUES ('CRITICAL', 'Verify early-warning and communication plans with authorities', 1, 30);
INSERT INTO preparedness_actions (risk_level, action_text, priority, due_in_days)
VALUES ('CRITICAL', 'Pre-position search-and-rescue teams and equipment', 1, 45);

-- What each role may do
INSERT INTO role_permissions (role_id, action_code)
SELECT r.role_id, a.action_code
FROM   roles r
JOIN  (SELECT 'ADMIN' role_name, 'RUN_LOAD'      action_code FROM dual UNION ALL
       SELECT 'ADMIN',           'MANAGE_USERS'              FROM dual UNION ALL
       SELECT 'ADMIN',           'SET_THRESHOLD'             FROM dual UNION ALL
       SELECT 'ADMIN',           'CORRECT_EVENT'             FROM dual UNION ALL
       SELECT 'ADMIN',           'VIEW_REPORTS'              FROM dual UNION ALL
       SELECT 'ANALYST',         'RECORD_EVENT'              FROM dual UNION ALL
       SELECT 'ANALYST',         'REVIEW_EVENT'              FROM dual UNION ALL
       SELECT 'ANALYST',         'HANDLE_ALERT'              FROM dual UNION ALL
       SELECT 'ANALYST',         'COMPUTE_RISK'              FROM dual UNION ALL
       SELECT 'ANALYST',         'VIEW_REPORTS'              FROM dual UNION ALL
       SELECT 'OFFICER',         'WATCH_REGION'              FROM dual UNION ALL
       SELECT 'OFFICER',         'VIEW_ALERTS'               FROM dual UNION ALL
       SELECT 'OFFICER',         'MANAGE_PLAN'               FROM dual UNION ALL
       SELECT 'OFFICER',         'VIEW_REPORTS'              FROM dual) a
ON r.role_name = a.role_name;

-- Demo users (ids are 1-4 on a fresh table: check with SELECT * FROM app_users)
INSERT INTO app_users (username, full_name, email, role_id)
SELECT 'admin_eric',    'Eric Admin',     'eric@example.org',  role_id FROM roles WHERE role_name = 'ADMIN';
INSERT INTO app_users (username, full_name, email, role_id)
SELECT 'analyst_amina', 'Amina Analyst',  'amina@example.org', role_id FROM roles WHERE role_name = 'ANALYST';
INSERT INTO app_users (username, full_name, email, role_id)
SELECT 'officer_grace', 'Grace Officer',  'grace@example.org', role_id FROM roles WHERE role_name = 'OFFICER';
INSERT INTO app_users (username, full_name, email, role_id)
SELECT 'officer_paul',  'Paul Officer',   'paul@example.org',  role_id FROM roles WHERE role_name = 'OFFICER';

COMMIT;

-- ---------------------------------------------------------------------
-- 3. pkg_rules: every business-rule limit in ONE place.
--    Live change in the demo = edit a constant here and recompile.
-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_rules AS
    -- R1: valid event values
    c_mag_min            CONSTANT NUMBER := -1;
    c_mag_max            CONSTANT NUMBER := 10;
    c_depth_min          CONSTANT NUMBER := -10;
    c_depth_max          CONSTANT NUMBER := 800;
    -- R3: automatic alerts
    c_default_alert_mag  CONSTANT NUMBER := 6.0;   -- used when a region has no own threshold
    c_severe_mag         CONSTANT NUMBER := 7.0;
    c_shallow_depth_km   CONSTANT NUMBER := 70;
    -- R4: allowed range for a region's alert threshold
    c_threshold_min      CONSTANT NUMBER := 4.0;
    c_threshold_max      CONSTANT NUMBER := 9.0;
    -- Risk levels (used by R7 escalation)
    c_damaging_mag       CONSTANT NUMBER := 5.0;   -- "damaging" = M5+ and shallow
    c_critical_per_year  CONSTANT NUMBER := 10;
    c_high_per_year      CONSTANT NUMBER := 3;
    c_medium_per_year    CONSTANT NUMBER := 1;
    c_critical_max_mag   CONSTANT NUMBER := 8.0;
    c_high_max_mag       CONSTANT NUMBER := 7.0;
    -- Officer watch list
    c_max_watch          CONSTANT NUMBER := 10;
END pkg_rules;
/

-- ---------------------------------------------------------------------
-- 4. pkg_security: access check + who is acting (for history)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_security AS
    -- Every action calls this first: user exists, is active, role allowed.
    PROCEDURE begin_action (p_user_id IN NUMBER, p_action IN VARCHAR2);
    PROCEDURE end_action;
    FUNCTION  app_user_id   RETURN NUMBER;
    FUNCTION  app_user_name RETURN VARCHAR2;
    FUNCTION  app_role      RETURN VARCHAR2;
    -- Helpers used by many packages
    FUNCTION  find_region (p_region_name IN VARCHAR2) RETURN NUMBER;
    PROCEDURE log_change  (p_action IN VARCHAR2, p_table IN VARCHAR2,
                           p_key IN VARCHAR2, p_old IN VARCHAR2, p_new IN VARCHAR2);
END pkg_security;
/

CREATE OR REPLACE PACKAGE BODY pkg_security AS

    g_user_id    NUMBER;
    g_user_name  VARCHAR2(50);
    g_role       VARCHAR2(30);

    PROCEDURE begin_action (p_user_id IN NUMBER, p_action IN VARCHAR2) IS
        v_name    app_users.username%TYPE;
        v_active  app_users.is_active%TYPE;
        v_role    roles.role_name%TYPE;
        v_allowed NUMBER;
    BEGIN
        end_action;   -- never keep an old identity

        BEGIN
            SELECT u.username, u.is_active, r.role_name
            INTO   v_name, v_active, v_role
            FROM   app_users u
            JOIN   roles r ON r.role_id = u.role_id
            WHERE  u.user_id = p_user_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20003, 'User ' || p_user_id || ' does not exist.');
        END;

        IF v_active <> 'Y' THEN
            RAISE_APPLICATION_ERROR(-20001,
                'Your account (' || v_name || ') is inactive. Contact the admin.');
        END IF;

        SELECT COUNT(*) INTO v_allowed
        FROM   role_permissions rp
        JOIN   roles r ON r.role_id = rp.role_id
        WHERE  r.role_name = v_role
        AND    rp.action_code = p_action;

        IF v_allowed = 0 THEN
            RAISE_APPLICATION_ERROR(-20002, 'Role ' || v_role || ' cannot ' || p_action || '.');
        END IF;

        g_user_id   := p_user_id;
        g_user_name := v_name;
        g_role      := v_role;
    END begin_action;

    PROCEDURE end_action IS
    BEGIN
        g_user_id   := NULL;
        g_user_name := NULL;
        g_role      := NULL;
    END end_action;

    FUNCTION app_user_id   RETURN NUMBER   IS BEGIN RETURN g_user_id;   END;
    FUNCTION app_user_name RETURN VARCHAR2 IS BEGIN RETURN g_user_name; END;
    FUNCTION app_role      RETURN VARCHAR2 IS BEGIN RETURN g_role;      END;

    FUNCTION find_region (p_region_name IN VARCHAR2) RETURN NUMBER IS
        v_id NUMBER;
    BEGIN
        SELECT region_id INTO v_id
        FROM   regions
        WHERE  UPPER(region_name) = UPPER(TRIM(p_region_name));
        RETURN v_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20020, 'Region "' || p_region_name || '" was not found.');
    END find_region;

    PROCEDURE log_change (p_action IN VARCHAR2, p_table IN VARCHAR2,
                          p_key IN VARCHAR2, p_old IN VARCHAR2, p_new IN VARCHAR2) IS
    BEGIN
        INSERT INTO audit_log (username, action, table_name, record_key, old_value, new_value)
        VALUES (NVL(g_user_name, 'DB:' || USER), SUBSTR(p_action, 1, 20), p_table,
                SUBSTR(p_key, 1, 100), SUBSTR(p_old, 1, 4000), SUBSTR(p_new, 1, 4000));
    END log_change;

END pkg_security;
/

-- ---------------------------------------------------------------------
-- 5. pkg_checks: rule R1 in one reusable procedure
-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_checks AS
    PROCEDURE validate_event (p_latitude IN NUMBER, p_longitude IN NUMBER,
                              p_depth_km IN NUMBER, p_magnitude IN NUMBER);
END pkg_checks;
/

CREATE OR REPLACE PACKAGE BODY pkg_checks AS
    PROCEDURE validate_event (p_latitude IN NUMBER, p_longitude IN NUMBER,
                              p_depth_km IN NUMBER, p_magnitude IN NUMBER) IS
    BEGIN
        IF p_magnitude IS NULL
           OR p_magnitude NOT BETWEEN pkg_rules.c_mag_min AND pkg_rules.c_mag_max THEN
            RAISE_APPLICATION_ERROR(-20011,
                'Magnitude ' || NVL(TO_CHAR(p_magnitude), 'NULL') || ' is not valid. It must be between ' ||
                pkg_rules.c_mag_min || ' and ' || pkg_rules.c_mag_max || ' (rule R1).');
        END IF;
        IF p_depth_km IS NOT NULL
           AND p_depth_km NOT BETWEEN pkg_rules.c_depth_min AND pkg_rules.c_depth_max THEN
            RAISE_APPLICATION_ERROR(-20012,
                'Depth ' || p_depth_km || ' km is not valid. It must be between ' ||
                pkg_rules.c_depth_min || ' and ' || pkg_rules.c_depth_max || ' km (rule R1).');
        END IF;
        IF p_latitude IS NULL OR p_longitude IS NULL
           OR p_latitude NOT BETWEEN -90 AND 90 OR p_longitude NOT BETWEEN -180 AND 180 THEN
            RAISE_APPLICATION_ERROR(-20013,
                'Coordinates (' || p_latitude || ', ' || p_longitude ||
                ') are not on Earth (rule R1).');
        END IF;
    END validate_event;
END pkg_checks;
/

-- ---------------------------------------------------------------------
-- 6. pkg_ui: tidy DBMS_OUTPUT formatting for the interface
-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_ui AS
    PROCEDURE header (p_title IN VARCHAR2);
    PROCEDURE kv     (p_label IN VARCHAR2, p_value IN VARCHAR2);
    PROCEDURE ok     (p_message IN VARCHAR2);
    PROCEDURE sep;
END pkg_ui;
/

CREATE OR REPLACE PACKAGE BODY pkg_ui AS
    PROCEDURE header (p_title IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(RPAD('=', 70, '='));
        DBMS_OUTPUT.PUT_LINE('  ' || UPPER(p_title));
        DBMS_OUTPUT.PUT_LINE(RPAD('=', 70, '='));
    END;
    PROCEDURE kv (p_label IN VARCHAR2, p_value IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(RPAD(p_label || ':', 28) || p_value);
    END;
    PROCEDURE ok (p_message IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('OK: ' || p_message);
    END;
    PROCEDURE sep IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 70, '-'));
    END;
END pkg_ui;
/

-- ---------------------------------------------------------------------
-- 7. AUTOMATIC ACTIONS (triggers). #1 trg_eq_classify is in 01_tables.sql
-- ---------------------------------------------------------------------

-- #2  R3: a strong earthquake creates an alert automatically
CREATE OR REPLACE TRIGGER trg_eq_alert
AFTER INSERT ON earthquakes
FOR EACH ROW
WHEN (NEW.event_type = 'earthquake')
DECLARE
    v_threshold NUMBER;
    v_level     VARCHAR2(20);
BEGIN
    BEGIN
        SELECT min_alert_mag INTO v_threshold
        FROM   alert_thresholds WHERE region_id = :NEW.region_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN v_threshold := pkg_rules.c_default_alert_mag;
    END;

    IF :NEW.magnitude >= v_threshold THEN
        IF :NEW.magnitude >= pkg_rules.c_severe_mag
           AND NVL(:NEW.depth_km, 0) < pkg_rules.c_shallow_depth_km THEN
            v_level := 'SEVERE';
        ELSIF :NEW.magnitude >= pkg_rules.c_severe_mag THEN
            v_level := 'WARNING';
        ELSE
            v_level := 'WATCH';
        END IF;

        INSERT INTO alerts (event_id, region_id, alert_level)
        VALUES (:NEW.event_id, :NEW.region_id, v_level);
    END IF;
END;
/

-- #3  Running totals per region (event count and strongest magnitude)
CREATE OR REPLACE TRIGGER trg_eq_region_totals
AFTER INSERT ON earthquakes
FOR EACH ROW
WHEN (NEW.event_type = 'earthquake')
BEGIN
    UPDATE regions
    SET    event_count   = event_count + 1,
           max_magnitude = GREATEST(NVL(max_magnitude, :NEW.magnitude), :NEW.magnitude)
    WHERE  region_id = :NEW.region_id;
END;
/

-- #4  R5: a reviewed event is locked; only an ADMIN may change it.
--     Also blocks direct UPDATEs typed in SQL Developer.
CREATE OR REPLACE TRIGGER trg_eq_lock_reviewed
BEFORE UPDATE ON earthquakes
FOR EACH ROW
WHEN (OLD.review_status = 'reviewed')
BEGIN
    IF NVL(pkg_security.app_role, 'NONE') <> 'ADMIN' THEN
        RAISE_APPLICATION_ERROR(-20015,
            'Event ' || :OLD.event_id || ' is reviewed and locked. Only an ADMIN can correct it ' ||
            'with pkg_admin.correct_event (rule R5).');
    END IF;
END;
/

-- #5  R6: a plan cannot be completed without a note; due date not in the past.
--     Also fills completed_at automatically.
CREATE OR REPLACE TRIGGER trg_plan_rules
BEFORE INSERT OR UPDATE ON preparedness_plans
FOR EACH ROW
BEGIN
    IF INSERTING AND :NEW.due_date < TRUNC(SYSDATE) THEN
        RAISE_APPLICATION_ERROR(-20017,
            'Due date ' || TO_CHAR(:NEW.due_date, 'YYYY-MM-DD') || ' is in the past (rule R6).');
    END IF;

    IF :NEW.status = 'COMPLETED' THEN
        IF TRIM(:NEW.completion_note) IS NULL THEN
            RAISE_APPLICATION_ERROR(-20016,
                'Plan ' || :NEW.plan_id || ' cannot be completed without a completion note (rule R6).');
        END IF;
        :NEW.completed_at := NVL(:NEW.completed_at, SYSTIMESTAMP);
    END IF;
END;
/

-- #6  R7: when a region's risk level goes UP, create its preparedness plans
CREATE OR REPLACE TRIGGER trg_risk_escalation
AFTER INSERT OR UPDATE OF risk_level ON region_risk
FOR EACH ROW
DECLARE
    v_old_rank NUMBER;
    v_new_rank NUMBER;

    FUNCTION level_rank (p_level IN VARCHAR2) RETURN NUMBER IS
    BEGIN
        RETURN CASE p_level WHEN 'LOW' THEN 1 WHEN 'MEDIUM' THEN 2
                            WHEN 'HIGH' THEN 3 WHEN 'CRITICAL' THEN 4 ELSE 0 END;
    END;
BEGIN
    IF INSERTING THEN
        v_old_rank := 0;
    ELSE
        v_old_rank := level_rank(:OLD.risk_level);
    END IF;
    v_new_rank := level_rank(:NEW.risk_level);

    IF v_new_rank > v_old_rank THEN
        INSERT INTO preparedness_plans (region_id, action_id, risk_level, due_date)
        SELECT :NEW.region_id, a.action_id, a.risk_level, TRUNC(SYSDATE) + a.due_in_days
        FROM   preparedness_actions a
        WHERE  CASE a.risk_level WHEN 'LOW' THEN 1 WHEN 'MEDIUM' THEN 2
                                 WHEN 'HIGH' THEN 3 WHEN 'CRITICAL' THEN 4 END
               BETWEEN v_old_rank + 1 AND v_new_rank
        AND    NOT EXISTS (SELECT 1 FROM preparedness_plans p
                           WHERE p.region_id = :NEW.region_id AND p.action_id = a.action_id);
    END IF;
END;
/

-- ---------------------------------------------------------------------
-- 8. HISTORY: who did what, when (audit triggers)
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_audit_earthquakes
AFTER INSERT OR UPDATE ON earthquakes
FOR EACH ROW
BEGIN
    -- Bulk ETL inserts (no app user) are recorded in LOAD_RUNS instead
    IF INSERTING AND pkg_security.app_user_name IS NOT NULL THEN
        pkg_security.log_change('RECORD_EVENT', 'EARTHQUAKES', :NEW.event_id, NULL,
            'mag=' || :NEW.magnitude || ' depth=' || :NEW.depth_km);
    ELSIF UPDATING THEN
        pkg_security.log_change(
            CASE WHEN :OLD.review_status <> :NEW.review_status THEN 'REVIEW' ELSE 'CORRECT_EVENT' END,
            'EARTHQUAKES', :NEW.event_id,
            'mag=' || :OLD.magnitude || ' status=' || :OLD.review_status,
            'mag=' || :NEW.magnitude || ' status=' || :NEW.review_status);
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_audit_users
AFTER UPDATE OF is_active, role_id ON app_users
FOR EACH ROW
BEGIN
    pkg_security.log_change(
        CASE WHEN :NEW.is_active = 'N' AND :OLD.is_active = 'Y' THEN 'DEACTIVATE'
             WHEN :NEW.is_active = 'Y' AND :OLD.is_active = 'N' THEN 'ACTIVATE'
             ELSE 'CHANGE_ROLE' END,
        'APP_USERS', :NEW.username,
        'active=' || :OLD.is_active || ' role=' || :OLD.role_id,
        'active=' || :NEW.is_active || ' role=' || :NEW.role_id);
END;
/

CREATE OR REPLACE TRIGGER trg_audit_thresholds
AFTER INSERT OR UPDATE ON alert_thresholds
FOR EACH ROW
BEGIN
    pkg_security.log_change('SET_THRESHOLD', 'ALERT_THRESHOLDS', TO_CHAR(:NEW.region_id),
        TO_CHAR(:OLD.min_alert_mag), TO_CHAR(:NEW.min_alert_mag));
END;
/

CREATE OR REPLACE TRIGGER trg_audit_alerts
AFTER UPDATE OF status ON alerts
FOR EACH ROW
BEGIN
    pkg_security.log_change('ALERT_' || :NEW.status, 'ALERTS', TO_CHAR(:NEW.alert_id),
        :OLD.status, :NEW.status);
END;
/

CREATE OR REPLACE TRIGGER trg_audit_plans
AFTER INSERT OR UPDATE OF status ON preparedness_plans
FOR EACH ROW
BEGIN
    pkg_security.log_change(
        CASE WHEN INSERTING THEN 'PLAN_CREATED' ELSE 'PLAN_' || :NEW.status END,
        'PREPAREDNESS_PLANS', TO_CHAR(:NEW.plan_id),
        :OLD.status, :NEW.status || ' (region ' || :NEW.region_id || ')');
END;
/

-- ---------------------------------------------------------------------
-- 9. One-time sync: region totals for the events loaded before trigger #3
-- ---------------------------------------------------------------------
UPDATE regions r
SET   (event_count, max_magnitude) =
      (SELECT COUNT(*), MAX(e.magnitude)
       FROM   earthquakes e
       WHERE  e.region_id = r.region_id AND e.event_type = 'earthquake');
COMMIT;
