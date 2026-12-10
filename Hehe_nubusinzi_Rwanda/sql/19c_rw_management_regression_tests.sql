-- Phase 6 management regression tests.
-- Execute manually as HEHE_RW in XEPDB1 with private SQL*Plus prompts.
-- All alert, warning and audit changes are rolled back.
SET SERVEROUTPUT ON
SET VERIFY OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
ACCEPT admin_pw CHAR PROMPT 'Admin password: ' HIDE
ACCEPT analyst_pw CHAR PROMPT 'Analyst password: ' HIDE
ACCEPT officer_pw CHAR PROMPT 'Officer password: ' HIDE
DECLARE
    v_forecast NUMBER; v_district NUMBER; v_other NUMBER; v_warning NUMBER; v_count NUMBER; v_pass NUMBER := 0;
    PROCEDURE pass(p_text VARCHAR2) IS BEGIN v_pass := v_pass + 1; DBMS_OUTPUT.PUT_LINE('PASS: ' || p_text); END;
BEGIN
    SAVEPOINT phase6_management_tests;
    SELECT MIN(alert_id) KEEP (DENSE_RANK FIRST ORDER BY alert_id) INTO v_forecast FROM alerts WHERE alert_type = 'FORECAST';
    SELECT district_id INTO v_district FROM app_users u WHERE u.username = 'officer';
    SELECT MIN(alert_id) INTO v_other FROM alerts WHERE alert_type = 'DISTRICT' AND district_id <> v_district;

    pkg_rw_security.login('admin', '&admin_pw');
    pkg_rw_management.acknowledge_alert(v_forecast);
    pkg_rw_management.close_alert(v_forecast);
    pass('Administrator manages national forecast alert');
    pkg_rw_security.logout;

    pkg_rw_security.login('analyst', '&analyst_pw');
    BEGIN pkg_rw_management.acknowledge_alert(v_forecast); RAISE_APPLICATION_ERROR(-20999, 'Analyst mutation allowed');
    EXCEPTION WHEN OTHERS THEN IF SQLCODE = -20004 THEN pass('Analyst mutation denied'); ELSE RAISE; END IF; END;
    pkg_rw_security.logout;

    pkg_rw_security.login('officer', '&officer_pw');
    BEGIN pkg_rw_management.acknowledge_alert(v_forecast); RAISE_APPLICATION_ERROR(-20999, 'Officer national mutation allowed');
    EXCEPTION WHEN OTHERS THEN IF SQLCODE = -20005 THEN pass('Officer national mutation denied'); ELSE RAISE; END IF; END;
    BEGIN pkg_rw_management.acknowledge_alert(v_other); RAISE_APPLICATION_ERROR(-20999, 'Officer cross-district mutation allowed');
    EXCEPTION WHEN OTHERS THEN IF SQLCODE = -20005 THEN pass('Officer cross-district mutation denied'); ELSE RAISE; END IF; END;
    SELECT MIN(alert_id) INTO v_count FROM alerts WHERE alert_type = 'DISTRICT' AND district_id = v_district AND status = 'OPEN';
    IF v_count IS NOT NULL THEN
        pkg_rw_management.acknowledge_alert(v_count);
        BEGIN pkg_rw_management.issue_warning(v_count, ''); RAISE_APPLICATION_ERROR(-20999, 'Invalid warning accepted');
        EXCEPTION WHEN OTHERS THEN IF SQLCODE = -20304 THEN pass('Warning message validation'); ELSE RAISE; END IF; END;
        pkg_rw_management.issue_warning(v_count, 'Temporary Phase 6 test warning');
        SELECT MAX(warning_id) INTO v_warning FROM warnings WHERE alert_id = v_count;
        pkg_rw_management.withdraw_warning(v_warning);
        pass('Warning issue and withdrawal');
    END IF;
    pkg_rw_management.acknowledge_district_alerts(v_district);
    pass('Bulk district acknowledgement authorized');
    pkg_rw_security.logout;

    ROLLBACK TO phase6_management_tests;
    DBMS_OUTPUT.PUT_LINE('Management regression tests passed: ' || v_pass);
EXCEPTION WHEN OTHERS THEN ROLLBACK; pkg_rw_security.logout; RAISE;
END;
/
UNDEFINE admin_pw
UNDEFINE analyst_pw
UNDEFINE officer_pw
