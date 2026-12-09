CREATE OR REPLACE PROCEDURE log_audit (
    p_table  IN VARCHAR2,
    p_key    IN VARCHAR2,
    p_action IN VARCHAR2,
    p_old    IN VARCHAR2,
    p_new    IN VARCHAR2,
    p_note   IN VARCHAR2 DEFAULT NULL
) IS
BEGIN
    INSERT INTO audit_log (table_name, record_key, action_type, old_value, new_value, changed_by, audit_note)
    VALUES (p_table, p_key, p_action, p_old, p_new,
            NVL(SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER'), USER), p_note);
END log_audit;
/

CREATE OR REPLACE TRIGGER trg_audit_circuits
AFTER INSERT OR UPDATE OR DELETE ON circuits
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        log_audit('CIRCUITS', :NEW.circuit_id, 'INSERT', NULL,
                  'risk=' || :NEW.risk_status || '; cert=' || :NEW.certification_status);
    ELSIF UPDATING THEN
        IF :OLD.risk_status <> :NEW.risk_status
           OR :OLD.certification_status <> :NEW.certification_status THEN
            log_audit('CIRCUITS', :NEW.circuit_id, 'UPDATE',
                      'risk=' || :OLD.risk_status || '; cert=' || :OLD.certification_status,
                      'risk=' || :NEW.risk_status || '; cert=' || :NEW.certification_status);
        END IF;
    ELSE
        log_audit('CIRCUITS', :OLD.circuit_id, 'DELETE',
                  'risk=' || :OLD.risk_status || '; cert=' || :OLD.certification_status, NULL);
    END IF;
END trg_audit_circuits;
/

CREATE OR REPLACE TRIGGER trg_audit_seasons
AFTER INSERT OR UPDATE OR DELETE ON seasons
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        log_audit('SEASONS', :NEW.season_year, 'INSERT', NULL, 'is_locked=' || :NEW.is_locked);
    ELSIF UPDATING THEN
        IF :OLD.is_locked <> :NEW.is_locked THEN
            log_audit('SEASONS', :NEW.season_year, 'UPDATE',
                      'is_locked=' || :OLD.is_locked, 'is_locked=' || :NEW.is_locked);
        END IF;
    ELSE
        log_audit('SEASONS', :OLD.season_year, 'DELETE', 'is_locked=' || :OLD.is_locked, NULL);
    END IF;
END trg_audit_seasons;
/

CREATE OR REPLACE TRIGGER trg_audit_race_results
AFTER INSERT OR UPDATE OR DELETE ON race_results
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        log_audit('RACE_RESULTS', :NEW.result_id, 'INSERT', NULL,
                  'race=' || :NEW.race_id || '; driver=' || :NEW.driver_id ||
                  '; constructor=' || :NEW.constructor_id || '; status=' || :NEW.status_id);
    ELSIF UPDATING THEN
        IF :OLD.status_id <> :NEW.status_id
           OR :OLD.position_order <> :NEW.position_order
           OR :OLD.constructor_id <> :NEW.constructor_id THEN
            log_audit('RACE_RESULTS', :NEW.result_id, 'UPDATE',
                      'status=' || :OLD.status_id || '; position=' || :OLD.position_order ||
                      '; constructor=' || :OLD.constructor_id,
                      'status=' || :NEW.status_id || '; position=' || :NEW.position_order ||
                      '; constructor=' || :NEW.constructor_id);
        END IF;
    ELSE
        log_audit('RACE_RESULTS', :OLD.result_id, 'DELETE',
                  'race=' || :OLD.race_id || '; driver=' || :OLD.driver_id ||
                  '; constructor=' || :OLD.constructor_id || '; status=' || :OLD.status_id, NULL);
    END IF;
END trg_audit_race_results;
/

CREATE OR REPLACE TRIGGER trg_audit_app_users
AFTER INSERT OR UPDATE OR DELETE ON app_users
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        log_audit('APP_USERS', :NEW.user_id, 'INSERT', NULL,
                  'username=' || :NEW.username || '; role=' || :NEW.role_id ||
                  '; status=' || :NEW.account_status);
    ELSIF UPDATING THEN
        IF :OLD.role_id <> :NEW.role_id
           OR :OLD.account_status <> :NEW.account_status
           OR NVL(:OLD.constructor_id, 0) <> NVL(:NEW.constructor_id, 0) THEN
            log_audit('APP_USERS', :NEW.user_id, 'UPDATE',
                      'role=' || :OLD.role_id || '; status=' || :OLD.account_status ||
                      '; constructor=' || :OLD.constructor_id,
                      'role=' || :NEW.role_id || '; status=' || :NEW.account_status ||
                      '; constructor=' || :NEW.constructor_id);
        END IF;
    ELSE
        log_audit('APP_USERS', :OLD.user_id, 'DELETE',
                  'username=' || :OLD.username || '; role=' || :OLD.role_id, NULL);
    END IF;
END trg_audit_app_users;
/

SELECT trigger_name, table_name, status
FROM user_triggers
ORDER BY trigger_name;
