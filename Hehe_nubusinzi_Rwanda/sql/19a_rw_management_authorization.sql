-- Phase 6 migration 19a: role-aware alert and warning management.
-- Run as HEHE_RW in XEPDB1. No tables or permanent data are created here.
BEGIN
    IF USER <> 'HEHE_RW' OR UPPER(SYS_CONTEXT('USERENV','SERVICE_NAME')) NOT LIKE 'XEPDB1%' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW in XEPDB1.');
    END IF;
END;
/

CREATE OR REPLACE PACKAGE pkg_rw_management AS
    PROCEDURE acknowledge_alert(p_alert NUMBER);
    PROCEDURE close_alert(p_alert NUMBER);
    PROCEDURE issue_warning(p_alert NUMBER, p_message VARCHAR2);
    PROCEDURE withdraw_warning(p_warning NUMBER);
    PROCEDURE set_threshold(p_name VARCHAR2, p_value NUMBER);
    PROCEDURE acknowledge_district_alerts(p_district NUMBER);
END;
/

CREATE OR REPLACE PACKAGE BODY pkg_rw_management AS
    PROCEDURE check_alert_access(p_alert NUMBER, p_district OUT NUMBER, p_type OUT VARCHAR2) IS
        v_user NUMBER;
        v_role roles.role_name%TYPE;
        v_assigned NUMBER;
    BEGIN
        SELECT district_id, alert_type INTO p_district, p_type
        FROM alerts WHERE alert_id = p_alert;
        v_user := pkg_rw_security.current_user_id;
        SELECT r.role_name, u.district_id INTO v_role, v_assigned
        FROM app_users u JOIN roles r ON r.role_id = u.role_id
        WHERE u.user_id = v_user;

        IF v_role = 'ADMIN' THEN
            RETURN;
        ELSIF v_role = 'OFFICER' AND p_type = 'DISTRICT'
              AND p_district IS NOT NULL AND p_district = v_assigned THEN
            RETURN;
        ELSIF v_role = 'OFFICER' THEN
            RAISE_APPLICATION_ERROR(-20005, 'You can only manage your assigned district.');
        ELSE
            RAISE_APPLICATION_ERROR(-20004, 'You do not have permission.');
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20301, 'Alert not found.');
    END;

    PROCEDURE check_district_scope(p_district NUMBER) IS
        v_user NUMBER;
        v_role roles.role_name%TYPE;
        v_assigned NUMBER;
    BEGIN
        IF p_district IS NULL THEN
            RAISE_APPLICATION_ERROR(-20301, 'District is required.');
        END IF;
        v_user := pkg_rw_security.current_user_id;
        SELECT r.role_name, u.district_id INTO v_role, v_assigned
        FROM app_users u JOIN roles r ON r.role_id = u.role_id
        WHERE u.user_id = v_user;
        IF v_role = 'ADMIN' THEN
            RETURN;
        ELSIF v_role = 'OFFICER' AND v_assigned = p_district THEN
            RETURN;
        ELSIF v_role = 'OFFICER' THEN
            RAISE_APPLICATION_ERROR(-20005, 'You can only manage your assigned district.');
        ELSE
            RAISE_APPLICATION_ERROR(-20004, 'You do not have permission.');
        END IF;
    END;

    PROCEDURE acknowledge_alert(p_alert NUMBER) IS
        v_district NUMBER; v_type VARCHAR2(20);
    BEGIN
        check_alert_access(p_alert, v_district, v_type);
        UPDATE alerts SET status = 'ACKNOWLEDGED'
        WHERE alert_id = p_alert AND status = 'OPEN';
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20302, 'Alert must be open.');
        END IF;
    END;

    PROCEDURE close_alert(p_alert NUMBER) IS
        v_district NUMBER; v_type VARCHAR2(20);
    BEGIN
        check_alert_access(p_alert, v_district, v_type);
        UPDATE alerts SET status = 'CLOSED'
        WHERE alert_id = p_alert AND status = 'ACKNOWLEDGED';
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20303, 'Acknowledge the alert first.');
        END IF;
    END;

    PROCEDURE issue_warning(p_alert NUMBER, p_message VARCHAR2) IS
        v_status alerts.status%TYPE;
        v_district NUMBER; v_type VARCHAR2(20); v_user NUMBER;
    BEGIN
        check_alert_access(p_alert, v_district, v_type);
        SELECT status INTO v_status FROM alerts WHERE alert_id = p_alert FOR UPDATE;
        IF v_status <> 'ACKNOWLEDGED' THEN
            RAISE_APPLICATION_ERROR(-20303, 'Acknowledge the alert first.');
        END IF;
        IF TRIM(p_message) IS NULL OR LENGTH(p_message) > 1000 THEN
            RAISE_APPLICATION_ERROR(-20304, 'Enter a message of 1 to 1000 characters.');
        END IF;
        v_user := pkg_rw_security.current_user_id;
        INSERT INTO warnings (alert_id, issued_by, message)
        VALUES (p_alert, v_user, TRIM(p_message));
    END;

    PROCEDURE withdraw_warning(p_warning NUMBER) IS
        v_alert NUMBER; v_district NUMBER; v_type VARCHAR2(20);
    BEGIN
        SELECT alert_id INTO v_alert FROM warnings WHERE warning_id = p_warning;
        check_alert_access(v_alert, v_district, v_type);
        UPDATE warnings SET status = 'WITHDRAWN'
        WHERE warning_id = p_warning AND status = 'ACTIVE';
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20305, 'Warning is not active.');
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20306, 'Warning not found.');
    END;

    PROCEDURE set_threshold(p_name VARCHAR2, p_value NUMBER) IS
    BEGIN
        pkg_rw_security.check_role('ADMIN');
        IF p_name NOT IN ('DISTRICT_PREVALENCE', 'NATIONAL_CONSUMPTION')
           OR p_value IS NULL OR p_value < 0
           OR (p_name = 'DISTRICT_PREVALENCE' AND p_value > 100) THEN
            RAISE_APPLICATION_ERROR(-20307, 'Invalid threshold value.');
        END IF;
        UPDATE thresholds SET threshold_value = p_value
        WHERE threshold_name = p_name;
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20308, 'Threshold not found.');
        END IF;
    END;

    PROCEDURE acknowledge_district_alerts(p_district NUMBER) IS
        TYPE id_list IS TABLE OF NUMBER;
        v_ids id_list;
    BEGIN
        check_district_scope(p_district);
        SELECT alert_id BULK COLLECT INTO v_ids FROM alerts
        WHERE district_id = p_district AND alert_type = 'DISTRICT' AND status = 'OPEN';
        IF v_ids.COUNT > 0 THEN
            FORALL i IN 1 .. v_ids.COUNT
                UPDATE alerts SET status = 'ACKNOWLEDGED'
                WHERE alert_id = v_ids(i) AND district_id = p_district AND status = 'OPEN';
        END IF;
    END;
END;
/

DECLARE
    v_invalid NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_invalid FROM user_objects
    WHERE object_name = 'PKG_RW_MANAGEMENT' AND status <> 'VALID';
    IF v_invalid > 0 THEN
        RAISE_APPLICATION_ERROR(-20309, 'Management package compilation failed.');
    END IF;
END;
/
