-- =====================================================================
-- AIRSURE - 4 TRIGGERS & AUDIT HISTORY (08_triggers_and_audit.sql)
-- =====================================================================

-- 1. Trigger d'audit sur AIR_READINGS (INSERT / UPDATE / DELETE)
CREATE OR REPLACE TRIGGER trg_audit_air_readings
AFTER INSERT OR UPDATE OR DELETE ON air_readings
FOR EACH ROW
DECLARE
    v_action    VARCHAR2(40);
    v_rec_id    VARCHAR2(60);
    v_old_val   VARCHAR2(500);
    v_new_val   VARCHAR2(500);
BEGIN
    IF INSERTING THEN
        v_action  := 'INSERT';
        v_rec_id  := TO_CHAR(:NEW.reading_id);
        v_old_val := NULL;
        v_new_val := 'station=' || :NEW.station_id || ', val=' || :NEW.measured_val || ', status=' || :NEW.status;
    ELSIF UPDATING THEN
        v_action  := CASE
                        WHEN :OLD.status <> 'APPROVED' AND :NEW.status = 'APPROVED' THEN 'APPROVE'
                        WHEN :OLD.status <> 'REJECTED' AND :NEW.status = 'REJECTED' THEN 'REJECT'
                        ELSE 'UPDATE'
                     END;
        v_rec_id  := TO_CHAR(:NEW.reading_id);
        v_old_val := 'val=' || :OLD.measured_val || ', status=' || :OLD.status;
        v_new_val := 'val=' || :NEW.measured_val || ', status=' || :NEW.status;
    ELSIF DELETING THEN
        v_action  := 'DELETE';
        v_rec_id  := TO_CHAR(:OLD.reading_id);
        v_old_val := 'station=' || :OLD.station_id || ', val=' || :OLD.measured_val || ', status=' || :OLD.status;
        v_new_val := NULL;
    END IF;

    INSERT INTO audit_log (
        audit_id, changed_by, action_type, table_name, record_id, old_value, new_value, changed_at
    ) VALUES (
        seq_audit_log.NEXTVAL, USER, v_action, 'AIR_READINGS', v_rec_id, v_old_val, v_new_val, SYSDATE
    );
END;
/

-- 2. Trigger de validation et resolution sur AIR_ALERTS
CREATE OR REPLACE TRIGGER trg_air_alerts_audit_resolve
BEFORE INSERT OR UPDATE ON air_alerts
FOR EACH ROW
DECLARE
    v_action    VARCHAR2(40);
    v_old_val   VARCHAR2(500);
    v_new_val   VARCHAR2(500);
BEGIN
    IF INSERTING THEN
        :NEW.alert_status := NVL(:NEW.alert_status, 'OPEN');
        :NEW.triggered_at := NVL(:NEW.triggered_at, SYSDATE);
        v_action  := 'INSERT';
        v_old_val := NULL;
        v_new_val := 'severity=' || :NEW.severity || ', status=' || :NEW.alert_status || ', msg=' || SUBSTR(:NEW.alert_message, 1, 150);
    ELSIF UPDATING THEN
        IF :OLD.alert_status <> 'RESOLVED' AND :NEW.alert_status = 'RESOLVED' THEN
            :NEW.resolved_at := NVL(:NEW.resolved_at, SYSDATE);
            v_action := 'RESOLVE';
        ELSE
            v_action := 'UPDATE';
        END IF;
        v_old_val := 'status=' || :OLD.alert_status || ', note=' || SUBSTR(NVL(:OLD.resolution_note, ''), 1, 120);
        v_new_val := 'status=' || :NEW.alert_status || ', note=' || SUBSTR(NVL(:NEW.resolution_note, ''), 1, 120);
    END IF;

    INSERT INTO audit_log (
        audit_id, changed_by, action_type, table_name, record_id, old_value, new_value, changed_at
    ) VALUES (
        seq_audit_log.NEXTVAL, USER, v_action, 'AIR_ALERTS', TO_CHAR(:NEW.alert_id), v_old_val, v_new_val, SYSDATE
    );
END;
/

-- 3. Trigger d'audit sur STATIONS (changement de statut ou nouvelle station)
CREATE OR REPLACE TRIGGER trg_audit_stations
AFTER INSERT OR UPDATE ON stations
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        INSERT INTO audit_log (
            audit_id, changed_by, action_type, table_name, record_id, old_value, new_value, changed_at
        ) VALUES (
            seq_audit_log.NEXTVAL, USER, 'INSERT', 'STATIONS', TO_CHAR(:NEW.station_id),
            NULL, 'code=' || :NEW.station_code || ', status=' || :NEW.status, SYSDATE
        );
    ELSIF UPDATING AND (:OLD.status <> :NEW.status OR :OLD.station_name <> :NEW.station_name) THEN
        INSERT INTO audit_log (
            audit_id, changed_by, action_type, table_name, record_id, old_value, new_value, changed_at
        ) VALUES (
            seq_audit_log.NEXTVAL, USER, 'UPDATE', 'STATIONS', TO_CHAR(:NEW.station_id),
            'name=' || :OLD.station_name || ', status=' || :OLD.status,
            'name=' || :NEW.station_name || ', status=' || :NEW.status,
            SYSDATE
        );
    END IF;
END;
/

-- 4. Trigger d'audit sur APP_USERS (creation ou changement de role / statut)
CREATE OR REPLACE TRIGGER trg_audit_app_users
AFTER INSERT OR UPDATE ON app_users
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        INSERT INTO audit_log (
            audit_id, changed_by, action_type, table_name, record_id, old_value, new_value, changed_at
        ) VALUES (
            seq_audit_log.NEXTVAL, USER, 'INSERT', 'APP_USERS', TO_CHAR(:NEW.user_id),
            NULL, 'user=' || :NEW.username || ', role_id=' || :NEW.role_id || ', status=' || :NEW.account_status, SYSDATE
        );
    ELSIF UPDATING THEN
        INSERT INTO audit_log (
            audit_id, changed_by, action_type, table_name, record_id, old_value, new_value, changed_at
        ) VALUES (
            seq_audit_log.NEXTVAL, USER, 'UPDATE', 'APP_USERS', TO_CHAR(:NEW.user_id),
            'role_id=' || :OLD.role_id || ', status=' || :OLD.account_status,
            'role_id=' || :NEW.role_id || ', status=' || :NEW.account_status,
            SYSDATE
        );
    END IF;
END;
/

-- Verification des 4 triggers compiles
SELECT trigger_name, table_name, status
FROM user_triggers
WHERE trigger_name IN (
    'TRG_AUDIT_AIR_READINGS',
    'TRG_AIR_ALERTS_AUDIT_RESOLVE',
    'TRG_AUDIT_STATIONS',
    'TRG_AUDIT_APP_USERS'
)
ORDER BY trigger_name;