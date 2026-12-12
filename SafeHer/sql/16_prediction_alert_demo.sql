-- ======================================================================================================================
-- SafeHer | 16_prediction_alert_demo.sql
-- PURPOSE: Show the prediction rule working: a report from a high-need country creates an alert by itself.

-- AUTHOR: Munyemana Umuhoza Delice Christella | ID: 28208
-- ======================================================================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
  c_code  VARCHAR2(20);
  l_pred  NUMBER;
  l_cc    reports.country_code%TYPE;
  l_count NUMBER;

  PROCEDURE say(p_text IN VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(p_text);
  END say;

  FUNCTION get_uid(p_name IN VARCHAR2) RETURN NUMBER IS
    v NUMBER;
  BEGIN
    SELECT user_id INTO v FROM app_users WHERE username = p_name;
    RETURN v;
  END get_uid;
BEGIN
  SELECT MAX(predicted_value) INTO l_pred
  FROM predictions
  WHERE country_code = 'RWA'
    AND series_code  = safeher_rules_pkg.c_prediction_series
    AND target_year  = safeher_rules_pkg.c_prediction_year;

  say('Predicted level for Rwanda in ' || safeher_rules_pkg.c_prediction_year || ': ' || l_pred || '%');
  say('Limit for a high-need region (rule): ' || safeher_rules_pkg.c_high_need_pct || '%');

  say('=== 16A. A new report arrives. The system compares its country with the prediction ===');
  safeher_case_pkg.submit_report(get_uid('reporter1'), 'SURVIVOR', 'WEB', 'Gasabo',
                                 'N', 'N', 'N', 'N', 'N', c_code);

  SELECT country_code INTO l_cc FROM reports WHERE case_code = c_code;
  say('   Country on this report: ' || NVL(l_cc, '(empty)'));

  SELECT COUNT(*) INTO l_count
  FROM alerts a JOIN reports r ON r.report_id = a.report_id
  WHERE r.case_code = c_code AND a.alert_type = 'HIGH_NEED_REGION';

  IF l_count > 0 THEN
    say('   RESULT: HIGH_NEED_REGION alert created by the trigger.');
  ELSE
    say('   RESULT: no alert. The predicted level is not above the limit.');
  END IF;
END;
/

SELECT r.case_code, r.country_code, a.alert_type, a.message
FROM alerts a
JOIN reports r ON r.report_id = a.report_id
WHERE a.alert_type = 'HIGH_NEED_REGION'
ORDER BY a.alert_id;