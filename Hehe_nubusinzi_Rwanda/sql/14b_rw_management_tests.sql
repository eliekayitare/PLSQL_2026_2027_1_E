-- Run in HEHE_RW_PROJECT with F5, in a fresh worksheet.
SET SERVEROUTPUT ON
SET VERIFY OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW.');
    END IF;
END;
/
ACCEPT admin_pw CHAR PROMPT 'Admin password: ' HIDE
ACCEPT analyst_pw CHAR PROMPT 'Analyst password: ' HIDE
ACCEPT officer_pw CHAR PROMPT 'Officer password: ' HIDE
DECLARE
    v_alert NUMBER;
    v_other NUMBER;
    v_warning NUMBER;
    v_count NUMBER;
    v_pass NUMBER := 0;
    PROCEDURE check_test(p_count NUMBER, p_text VARCHAR2) IS
    BEGIN
        IF p_count <> 1 OR p_count IS NULL THEN
            RAISE_APPLICATION_ERROR(-20999, 'Failed: ' || p_text);
        END IF;
        v_pass := v_pass + 1;
        DBMS_OUTPUT.PUT_LINE('PASS: ' || p_text);
    END;
BEGIN
    pkg_rw_security.login('admin', '&admin_pw');
    SAVEPOINT before_tests;
    -- Gasabo has no real alert yet. Create a temporary test alert.
    UPDATE district_summary SET prevalence = 100 WHERE district_id = 12;
    SELECT alert_id INTO v_alert FROM alerts WHERE district_id = 12;
    SELECT MIN(alert_id) INTO v_other FROM alerts WHERE district_id <> 12;
    pkg_rw_management.set_threshold('DISTRICT_PREVALENCE', 31);
    SELECT COUNT(*) INTO v_count FROM thresholds
    WHERE threshold_name = 'DISTRICT_PREVALENCE' AND threshold_value = 31;
    check_test(v_count, 'Admin can change threshold');

    pkg_rw_security.login('analyst', '&analyst_pw');
    BEGIN
        pkg_rw_management.set_threshold('DISTRICT_PREVALENCE', 32);
        RAISE_APPLICATION_ERROR(-20999, 'Analyst changed threshold');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE <> -20004 THEN RAISE; END IF;
        check_test(1, 'Analyst denied threshold change');
    END;
    BEGIN
        pkg_rw_management.acknowledge_alert(v_alert);
        RAISE_APPLICATION_ERROR(-20999, 'Analyst managed alert');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE <> -20004 THEN RAISE; END IF;
        check_test(1, 'Analyst denied alert management');
    END;

    pkg_rw_security.login('officer', '&officer_pw');
    BEGIN
        pkg_rw_management.acknowledge_alert(v_other);
        RAISE_APPLICATION_ERROR(-20999, 'Other district access allowed');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE <> -20005 THEN RAISE; END IF;
        check_test(1, 'Officer denied other district');
    END;
    pkg_rw_management.acknowledge_alert(v_alert);
    SELECT COUNT(*) INTO v_count FROM alerts WHERE alert_id = v_alert AND status = 'ACKNOWLEDGED';
    check_test(v_count, 'Officer acknowledges own alert');
    pkg_rw_management.issue_warning(v_alert, 'Temporary test warning');
    SELECT MAX(warning_id) INTO v_warning FROM warnings WHERE alert_id = v_alert;
    SELECT COUNT(*) INTO v_count FROM warnings WHERE warning_id = v_warning AND status = 'ACTIVE';
    check_test(v_count, 'Warning issued');
    pkg_rw_management.withdraw_warning(v_warning);
    SELECT COUNT(*) INTO v_count FROM warnings WHERE warning_id = v_warning AND status = 'WITHDRAWN';
    check_test(v_count, 'Warning withdrawn');
    pkg_rw_management.close_alert(v_alert);
    SELECT COUNT(*) INTO v_count FROM alerts WHERE alert_id = v_alert AND status = 'CLOSED';
    check_test(v_count, 'Alert closed');

    -- Restore the temporary alert to OPEN to test the bulk procedure.
    UPDATE alerts SET status = 'OPEN' WHERE alert_id = v_alert;
    pkg_rw_management.acknowledge_district_alerts(12);
    SELECT COUNT(*) INTO v_count FROM alerts WHERE alert_id = v_alert AND status = 'ACKNOWLEDGED';
    check_test(v_count, 'FORALL acknowledges district alerts');
    ROLLBACK TO before_tests;
    pkg_rw_security.logout;
    DBMS_OUTPUT.PUT_LINE('Management tests passed: ' || v_pass || '/9');
    DBMS_OUTPUT.PUT_LINE('All test changes rolled back.');
EXCEPTION WHEN OTHERS THEN
    ROLLBACK;
    pkg_rw_security.logout;
    RAISE;
END;
/
UNDEFINE admin_pw
UNDEFINE analyst_pw
UNDEFINE officer_pw
SELECT COUNT(*) AS total_alerts FROM alerts;
SELECT threshold_name, threshold_value FROM thresholds ORDER BY threshold_name;
SET VERIFY ON
