-- Run as HEHE_RW_PROJECT with F5.
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW.');
    END IF;
END;
/

-- Record alert creation and status changes.
CREATE OR REPLACE TRIGGER trg_rw_audit_alert
AFTER INSERT OR UPDATE OF status ON alerts
FOR EACH ROW
DECLARE
    v_user NUMBER;
    v_action VARCHAR2(50);
BEGIN
    v_user := pkg_rw_security.current_user_id;
    IF INSERTING THEN
        v_action := 'CREATE_ALERT';
    ELSE
        v_action := 'UPDATE_ALERT';
    END IF;
    INSERT INTO audit_log (user_id, action, table_name, record_id, old_value, new_value)
    VALUES (v_user, v_action, 'ALERTS', :NEW.alert_id, :OLD.status, :NEW.status);
END;
/
SHOW ERRORS TRIGGER trg_rw_audit_alert

-- Record warning creation, edits and withdrawal.
CREATE OR REPLACE TRIGGER trg_rw_audit_warning
AFTER INSERT OR UPDATE OF status, message ON warnings
FOR EACH ROW
DECLARE
    v_user NUMBER;
    v_action VARCHAR2(50);
BEGIN
    v_user := pkg_rw_security.current_user_id;
    IF INSERTING THEN
        v_action := 'CREATE_WARNING';
    ELSE
        v_action := 'UPDATE_WARNING';
    END IF;
    INSERT INTO audit_log (user_id, action, table_name, record_id, old_value, new_value)
    VALUES (v_user, v_action, 'WARNINGS', :NEW.warning_id,
        :OLD.status || ' ' || :OLD.message,
        :NEW.status || ' ' || :NEW.message);
END;
/
SHOW ERRORS TRIGGER trg_rw_audit_warning

-- Only administrators may change thresholds; record the old and new values.
CREATE OR REPLACE TRIGGER trg_rw_audit_threshold
BEFORE INSERT OR UPDATE ON thresholds
FOR EACH ROW
DECLARE
    v_user NUMBER;
    v_action VARCHAR2(50);
BEGIN
    pkg_rw_security.check_role('ADMIN');
    v_user := pkg_rw_security.current_user_id;
    :NEW.updated_by := v_user;
    :NEW.updated_at := SYSTIMESTAMP;
    IF INSERTING THEN
        v_action := 'CREATE_THRESHOLD';
    ELSE
        v_action := 'UPDATE_THRESHOLD';
    END IF;
    INSERT INTO audit_log (user_id, action, table_name, record_id, old_value, new_value)
    VALUES (v_user, v_action, 'THRESHOLDS', :NEW.threshold_id,
        TO_CHAR(:OLD.threshold_value), TO_CHAR(:NEW.threshold_value));
END;
/
SHOW ERRORS TRIGGER trg_rw_audit_threshold

SELECT object_name, status FROM user_objects
WHERE object_type = 'TRIGGER' AND object_name IN
('TRG_RW_AUDIT_ALERT', 'TRG_RW_AUDIT_WARNING', 'TRG_RW_AUDIT_THRESHOLD')
ORDER BY object_name;
