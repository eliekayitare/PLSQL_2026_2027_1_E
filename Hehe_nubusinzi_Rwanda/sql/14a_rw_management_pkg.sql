-- Run as HEHE_RW_PROJECT using F5.
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW.');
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
SHOW ERRORS
CREATE OR REPLACE PACKAGE BODY pkg_rw_management AS
    -- Officers may manage only alerts in their own district.
    PROCEDURE check_alert(p_alert NUMBER) IS
        v_district NUMBER;
    BEGIN
        SELECT district_id INTO v_district FROM alerts
        WHERE alert_id = p_alert;
        pkg_rw_security.check_district(v_district);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20301, 'Alert not found.');
    END;

    PROCEDURE acknowledge_alert(p_alert NUMBER) IS
    BEGIN
        check_alert(p_alert);
        UPDATE alerts SET status = 'ACKNOWLEDGED'
        WHERE alert_id = p_alert AND status = 'OPEN';
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20302, 'Alert must be open.');
        END IF;
    END;

    PROCEDURE close_alert(p_alert NUMBER) IS
    BEGIN
        check_alert(p_alert);
        UPDATE alerts SET status = 'CLOSED'
        WHERE alert_id = p_alert AND status = 'ACKNOWLEDGED';
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20303, 'Acknowledge the alert first.');
        END IF;
    END;

    PROCEDURE issue_warning(p_alert NUMBER, p_message VARCHAR2) IS
        v_status alerts.status%TYPE;
        v_user NUMBER;
    BEGIN
        check_alert(p_alert);
        SELECT status INTO v_status FROM alerts
        WHERE alert_id = p_alert FOR UPDATE;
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
        v_alert NUMBER;
    BEGIN
        SELECT alert_id INTO v_alert FROM warnings WHERE warning_id = p_warning;
        check_alert(v_alert);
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
        IF p_value IS NULL OR p_value < 0 OR
           (p_name = 'DISTRICT_PREVALENCE' AND p_value > 100) THEN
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
        pkg_rw_security.check_district(p_district);
        SELECT alert_id BULK COLLECT INTO v_ids FROM alerts
        WHERE district_id = p_district AND status = 'OPEN';
        IF v_ids.COUNT > 0 THEN
            FORALL i IN 1 .. v_ids.COUNT
                UPDATE alerts SET status = 'ACKNOWLEDGED'
                WHERE alert_id = v_ids(i) AND district_id = p_district
                  AND status = 'OPEN';
        END IF;
    END;
END;
/
SHOW ERRORS
SELECT object_name, object_type, status FROM user_objects
WHERE object_name = 'PKG_RW_MANAGEMENT' ORDER BY object_type;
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
