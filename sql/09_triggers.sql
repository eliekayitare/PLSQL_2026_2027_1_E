-- 09_triggers.sql  (run in the wildlife connection, with F5)
-- 4 automatic actions + the history (audit) triggers.
-- Every trigger skips its per-row work while pkg_load runs (pkg_ctl.g_bulk_load).

------------------------------------------------------------------
-- TRIGGER 1 (rule 4): set the status of a new strike automatically
--   damaging strike -> NEEDS_ANALYST_REVIEW, otherwise PENDING_REVIEW
------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_strike_status
BEFORE INSERT ON strikes
FOR EACH ROW
DECLARE
    l_damaging damage_levels.is_damaging%TYPE := 'N';
BEGIN
    IF pkg_ctl.g_bulk_load THEN
        RETURN;                       -- FAA history keeps the status the loader gave it
    END IF;

    IF :NEW.damage_code IS NOT NULL THEN
        SELECT is_damaging INTO l_damaging
        FROM   damage_levels WHERE damage_code = :NEW.damage_code;
    END IF;

    IF l_damaging = 'Y' THEN
        :NEW.status := 'NEEDS_ANALYST_REVIEW';
    ELSE
        :NEW.status := 'PENDING_REVIEW';
    END IF;
END;
/

------------------------------------------------------------------
-- TRIGGER 2: keep each airport's strike total up to date
------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_airport_totals
AFTER INSERT ON strikes
FOR EACH ROW
BEGIN
    IF pkg_ctl.g_bulk_load THEN
        RETURN;                       -- the loader counts all airports at the end
    END IF;

    UPDATE airports
    SET    strike_count = strike_count + 1
    WHERE  airport_id = :NEW.airport_id;
END;
/

------------------------------------------------------------------
-- TRIGGER 3 (rule 6): when an airport's total passes the limit,
--   flag it HIGH_RISK and create an alert
------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_airport_risk_flag
BEFORE UPDATE OF strike_count ON airports
FOR EACH ROW
BEGIN
    IF pkg_ctl.g_bulk_load THEN
        RETURN;
    END IF;

    IF :NEW.strike_count > pkg_rules.c_high_risk_strikes AND :OLD.risk_flag = 'NORMAL' THEN
        :NEW.risk_flag := 'HIGH_RISK';
        INSERT INTO risk_alerts (airport_id, alert_type, message)
        VALUES (:NEW.airport_id, 'HIGH_RISK_AIRPORT',
                'Airport ' || :NEW.airport_id || ' passed ' || pkg_rules.c_high_risk_strikes
                || ' strikes (now ' || :NEW.strike_count || ') and is now HIGH_RISK (rule 6).');
    END IF;
END;
/

------------------------------------------------------------------
-- TRIGGER 4 (rule 5): strike reports are never deleted
------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_block_strike_delete
BEFORE DELETE ON strikes
FOR EACH ROW
BEGIN
    RAISE_APPLICATION_ERROR(-20030,
        'Strike ' || :OLD.strike_id || ' cannot be deleted. Reports are never deleted (rule 5).');
END;
/

------------------------------------------------------------------
-- HISTORY 1: every new strike and every status decision (review, close)
------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_audit_strikes
AFTER INSERT OR UPDATE ON strikes
FOR EACH ROW
BEGIN
    IF pkg_ctl.g_bulk_load THEN
        RETURN;                       -- the load itself is recorded in LOAD_RUNS
    END IF;

    IF INSERTING THEN
        INSERT INTO audit_log (app_user, action, table_name, record_id, new_value)
        VALUES (pkg_security.current_app_user, 'INSERT', 'STRIKES', :NEW.strike_id,
                'airport=' || :NEW.airport_id || ', species=' || :NEW.species_id
                || ', damage=' || :NEW.damage_code || ', status=' || :NEW.status);
    ELSIF UPDATING('STATUS') AND :OLD.status <> :NEW.status THEN
        INSERT INTO audit_log (app_user, action, table_name, record_id, old_value, new_value)
        VALUES (pkg_security.current_app_user,
                CASE :NEW.status WHEN 'CLOSED' THEN 'CLOSE' WHEN 'REVIEWED' THEN 'REVIEW' ELSE 'UPDATE' END,
                'STRIKES', :NEW.strike_id, :OLD.status, :NEW.status);
    END IF;
END;
/

------------------------------------------------------------------
-- HISTORY 2: changes to user accounts (status or role)
------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_audit_users
AFTER UPDATE OF status, role_id ON app_users
FOR EACH ROW
BEGIN
    INSERT INTO audit_log (app_user, action, table_name, record_id, old_value, new_value)
    VALUES (pkg_security.current_app_user, 'UPDATE', 'APP_USERS', :NEW.username,
            'status=' || :OLD.status || ', role=' || :OLD.role_id,
            'status=' || :NEW.status || ', role=' || :NEW.role_id);
END;
/

------------------------------------------------------------------
-- HISTORY 3: officer notes
------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_audit_officer_actions
AFTER INSERT ON officer_actions
FOR EACH ROW
BEGIN
    INSERT INTO audit_log (app_user, action, table_name, record_id, new_value)
    VALUES (pkg_security.current_app_user, 'NOTE', 'OFFICER_ACTIONS', :NEW.strike_id,
            SUBSTR(:NEW.action_text, 1, 500));
END;
/

------------------------------------------------------------------
-- Tests: SET SERVEROUTPUT ON, then each one with Ctrl+Enter (remove the -- first)
------------------------------------------------------------------
-- List the triggers (demo step 8)
-- SELECT trigger_name, triggering_event, table_name, status FROM user_triggers ORDER BY table_name, trigger_name;

-- T1 + T2: a damaging strike at Honolulu (PHNL) -> status NEEDS_ANALYST_REVIEW, PHNL total +1
-- SELECT airport_id, strike_count, risk_flag FROM airports WHERE airport_id = 'PHNL';
-- DECLARE l_id NUMBER; BEGIN pkg_strike.submit_strike(2, SYSDATE, 'PHNL', 'B-737-300', 'UNKBM', 'Approach', 300, 150, 'M', l_id); END;
-- /
-- SELECT airport_id, strike_count, risk_flag FROM airports WHERE airport_id = 'PHNL';

-- T3: set up PHNL just at the limit, then one more strike pushes it over -> HIGH_RISK + alert
-- UPDATE airports SET strike_count = 2000 WHERE airport_id = 'PHNL';
-- COMMIT;
-- DECLARE l_id NUMBER; BEGIN pkg_strike.submit_strike(2, SYSDATE, 'PHNL', 'B-737-300', 'UNKBM', 'Climb', 800, 160, 'N', l_id); END;
-- /
-- SELECT airport_id, strike_count, risk_flag FROM airports WHERE airport_id = 'PHNL';
-- SELECT alert_type, message FROM risk_alerts ORDER BY alert_id DESC FETCH FIRST 1 ROWS ONLY;
-- Put the real total back afterwards:
-- UPDATE airports a SET strike_count = (SELECT COUNT(*) FROM strikes s WHERE s.airport_id = a.airport_id), risk_flag = 'NORMAL' WHERE airport_id = 'PHNL';
-- COMMIT;

-- T4: try to delete a strike -> ORA-20030 (rule 5)
-- DELETE FROM strikes WHERE strike_id = 2000000;

-- History (demo step 9)
-- SELECT changed_at, app_user, action, table_name, record_id, old_value, new_value
-- FROM audit_log ORDER BY audit_id DESC FETCH FIRST 6 ROWS ONLY;








