-- Run using HEHE_RW_PROJECT with F5. All test changes are rolled back.
SET SERVEROUTPUT ON
SET VERIFY OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW.');
    END IF;
END;
/
ACCEPT admin_pw CHAR PROMPT 'Current admin password: ' HIDE
ACCEPT analyst_pw CHAR PROMPT 'Current analyst password: ' HIDE
DECLARE
    v_response NUMBER;
    v_district NUMBER;
    v_survey NUMBER;
    v_forecast NUMBER;
    v_alert NUMBER;
    v_warning NUMBER;
    v_user NUMBER;
    v_count NUMBER;
    v_status VARCHAR2(25);
    v_pass NUMBER := 0;
    PROCEDURE passed(p_text VARCHAR2) IS
    BEGIN
        v_pass := v_pass + 1;
        DBMS_OUTPUT.PUT_LINE('PASS: ' || p_text);
    END;
    PROCEDURE check_count(p_actual NUMBER, p_expected NUMBER, p_text VARCHAR2) IS
    BEGIN
        IF p_actual <> p_expected OR p_actual IS NULL THEN
            RAISE_APPLICATION_ERROR(-20999, 'Failed: ' || p_text);
        END IF;
        passed(p_text);
    END;
BEGIN
    pkg_rw_security.login('admin', '&admin_pw');
    v_user := pkg_rw_security.current_user_id;
    SAVEPOINT before_tests;

    SELECT MIN(response_id) INTO v_response FROM alcohol_responses;
    UPDATE alcohol_responses SET drinking_frequency = 96,
        drinking_quantity = NULL, consumption_status = 'UNKNOWN'
    WHERE response_id = v_response;
    SELECT consumption_status INTO v_status FROM alcohol_responses
    WHERE response_id = v_response;
    IF v_status <> 'NEVER' OR v_status IS NULL THEN
        RAISE_APPLICATION_ERROR(-20999, 'Classification failed');
    END IF;
    passed('Automatic consumption classification');

    -- Choose a district with no existing alert.
    SELECT district_id, survey_id INTO v_district, v_survey
    FROM district_summary s WHERE NOT EXISTS (
        SELECT 1 FROM alerts a WHERE a.district_id = s.district_id
        AND a.survey_id = s.survey_id) AND ROWNUM = 1;
    UPDATE district_summary SET prevalence = 100
    WHERE district_id = v_district AND survey_id = v_survey;
    SELECT COUNT(*) INTO v_count FROM alerts
    WHERE district_id = v_district AND survey_id = v_survey;
    check_count(v_count, 1, 'Automatic district alert');
    UPDATE district_summary SET prevalence = 99
    WHERE district_id = v_district AND survey_id = v_survey;
    SELECT COUNT(*) INTO v_count FROM alerts
    WHERE district_id = v_district AND survey_id = v_survey;
    check_count(v_count, 1, 'Duplicate district alert prevented');

    -- Temporary demonstration forecast, not a real prediction.
    INSERT INTO forecasts (forecast_year, model_name, predicted_value, mae, rmse, is_selected)
    VALUES (2100, 'LINEAR_REGRESSION', 5, 0, 0, 'N')
    RETURNING forecast_id INTO v_forecast;
    SELECT COUNT(*) INTO v_count FROM alerts WHERE forecast_id = v_forecast;
    check_count(v_count, 0, 'Unselected forecast does not alert');
    UPDATE forecasts SET is_selected = 'Y' WHERE forecast_id = v_forecast;
    SELECT COUNT(*) INTO v_count FROM alerts WHERE forecast_id = v_forecast;
    check_count(v_count, 1, 'Selected forecast generates alert');
    SELECT alert_id INTO v_alert FROM alerts WHERE forecast_id = v_forecast;
    UPDATE alerts SET status = 'ACKNOWLEDGED' WHERE alert_id = v_alert;
    SELECT COUNT(*) INTO v_count FROM audit_log WHERE table_name = 'ALERTS'
        AND record_id = v_alert AND user_id = v_user AND action = 'UPDATE_ALERT'
        AND old_value = 'OPEN' AND new_value = 'ACKNOWLEDGED';
    check_count(v_count, 1, 'Alert change audited');

    INSERT INTO warnings (alert_id, issued_by, message)
    VALUES (v_alert, v_user, 'Temporary test warning') RETURNING warning_id INTO v_warning;
    SELECT COUNT(*) INTO v_count FROM audit_log WHERE table_name = 'WARNINGS'
        AND record_id = v_warning AND user_id = v_user AND action = 'CREATE_WARNING';
    check_count(v_count, 1, 'Warning creation audited');
    BEGIN
        DELETE FROM alerts WHERE alert_id = v_alert;
        RAISE_APPLICATION_ERROR(-20999, 'Alert deletion allowed');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE <> -20210 THEN RAISE; END IF;
        passed('Alert deletion blocked');
    END;
    BEGIN
        DELETE FROM warnings WHERE warning_id = v_warning;
        RAISE_APPLICATION_ERROR(-20999, 'Warning deletion allowed');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE <> -20211 THEN RAISE; END IF;
        passed('Warning deletion blocked');
    END;

    UPDATE thresholds SET threshold_value = 31 WHERE threshold_name = 'DISTRICT_PREVALENCE';
    SELECT COUNT(*) INTO v_count FROM audit_log WHERE table_name = 'THRESHOLDS'
        AND action = 'UPDATE_THRESHOLD' AND user_id = v_user
        AND record_id = (SELECT threshold_id FROM thresholds WHERE threshold_name = 'DISTRICT_PREVALENCE')
        AND old_value = '30' AND new_value = '31';
    check_count(v_count, 1, 'Threshold change audited');
    pkg_rw_security.login('analyst', '&analyst_pw');
    BEGIN
        UPDATE thresholds SET threshold_value = 32 WHERE threshold_name = 'DISTRICT_PREVALENCE';
        RAISE_APPLICATION_ERROR(-20999, 'Analyst changed threshold');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE <> -20004 THEN RAISE; END IF;
        passed('Analyst threshold change blocked');
    END;
    ROLLBACK TO before_tests;
    pkg_rw_security.logout;
    DBMS_OUTPUT.PUT_LINE('Business rule tests passed: ' || v_pass || '/11');
    DBMS_OUTPUT.PUT_LINE('All test changes rolled back.');
EXCEPTION WHEN OTHERS THEN
    ROLLBACK;
    pkg_rw_security.logout;
    RAISE;
END;
/
UNDEFINE admin_pw
UNDEFINE analyst_pw
SELECT COUNT(*) AS district_alerts FROM alerts WHERE alert_type = 'DISTRICT';
SELECT COUNT(*) AS forecast_alerts FROM alerts WHERE alert_type = 'FORECAST';
SET VERIFY ON
