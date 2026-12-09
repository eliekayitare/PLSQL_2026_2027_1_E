-- Phase 6 checks: poverty history, the two forecast methods, the backtest, the selection,
-- the 2027 forecast and trigger T6. Every line must say PASS.
-- Needs: the administrator, the poverty history (07_seed/06_poverty_history.sql).
-- Creates two test users with RANDOM passwords, deleted at the end. The forecast stays
-- (run_forecast.sql replaces it). The rule change in the last part is undone, also on error.
-- Run as URUGO from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@tests/phase6_checks.sql'
SET VERIFY OFF FEEDBACK OFF SERVEROUTPUT ON LINESIZE 160
ACCEPT admin_user CHAR DEFAULT 'admin' PROMPT 'Admin username [admin]: '
ACCEPT admin_pw   CHAR PROMPT 'Admin password: ' HIDE

DECLARE
  l_admin    VARCHAR2(30)  := LOWER('&admin_user');
  l_admin_pw VARCHAR2(100) := '&admin_pw';
  l_pw1      VARCHAR2(20)  := DBMS_RANDOM.STRING('A', 10) || '7';
  l_pw2      VARCHAR2(20)  := DBMS_RANDOM.STRING('A', 10) || '7';
  l_start    TIMESTAMP     := SYSTIMESTAMP;
  l_stall    NUMBER;                  -- FORECAST_STALL_PP_YEAR before the test
  l_pass     PLS_INTEGER := 0;
  l_fail     PLS_INTEGER := 0;
  l_loc      NUMBER;
  n          NUMBER;
  m          NUMBER;
  x          NUMBER;
  y          NUMBER;
  s          VARCHAR2(400);

  PROCEDURE check_it (p_name VARCHAR2, p_ok BOOLEAN, p_detail VARCHAR2) IS
  BEGIN
    IF p_ok THEN l_pass := l_pass + 1; ELSE l_fail := l_fail + 1; END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD(CASE WHEN p_ok THEN 'PASS' ELSE 'FAIL' END, 6) || RPAD(p_name, 60) || p_detail);
  END check_it;

  PROCEDURE expect_error (p_name VARCHAR2, p_code NUMBER, p_plsql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE 'BEGIN ' || p_plsql || ' END;';
    check_it(p_name, FALSE, 'no error raised (expected ' || p_code || ')');
  EXCEPTION
    WHEN OTHERS THEN
      check_it(p_name, SQLCODE = p_code, 'ORA' || SQLCODE || ' ' || SUBSTR(SQLERRM, 12, 60));
  END expect_error;

  FUNCTION near (p_a NUMBER, p_b NUMBER, p_tolerance NUMBER DEFAULT 0.005) RETURN BOOLEAN IS
  BEGIN
    RETURN ABS(p_a - p_b) <= p_tolerance;
  END near;

  FUNCTION forecast_alerts RETURN NUMBER IS
    l_n NUMBER;
  BEGIN
    SELECT COUNT(*) INTO l_n FROM alert WHERE alert_type = 'FORECAST';
    RETURN l_n;
  END forecast_alerts;

  PROCEDURE set_stall (p_value NUMBER) IS     -- a committed rule change, as an admin would do it
  BEGIN
    UPDATE scenario_parameter SET param_value = p_value
     WHERE param_name = 'FORECAST_STALL_PP_YEAR' AND scenario_id IS NULL;
    COMMIT;
  END set_stall;

  PROCEDURE remove_test_data IS
  BEGIN
    DELETE FROM system_user WHERE username IN ('t6_analyst', 't6_auditor');
    COMMIT;
  END remove_test_data;
BEGIN
  remove_test_data;
  l_stall := pkg_assessment.param('FORECAST_STALL_PP_YEAR');
  pkg_security.login(l_admin, l_admin_pw);
  pkg_security.create_user('t6_analyst', l_pw1, 'Phase 6 test analyst', 'ANALYST');
  pkg_security.create_user('t6_auditor', l_pw2, 'Phase 6 test auditor', 'AUDITOR');

  DBMS_OUTPUT.PUT_LINE('--- poverty history (D17)');
  SELECT COUNT(*) INTO n FROM (
    SELECT poverty_line, eicv_round FROM poverty_history
     GROUP BY poverty_line, eicv_round HAVING COUNT(*) = 30);
  SELECT COUNT(*) INTO m FROM poverty_history;
  check_it('5 series of 30 districts (3 old line, 2 new line)', n = 5 AND m = 150, n || ' series, ' || m || ' rates');
  SELECT COUNT(*) INTO n FROM poverty_history h
   WHERE h.eicv_round = 5 AND h.poverty_line = 'OLD_2014'
     AND EXISTS (SELECT 1 FROM poverty_history n2 WHERE n2.location_id = h.location_id
                    AND n2.eicv_round = 5 AND n2.poverty_line = 'NEW_2024');
  check_it('EICV5 has a rate on each line (two series, not mixed)', n = 30, n || ' districts');
  SELECT COUNT(*) INTO n FROM poverty_history h1 JOIN poverty_history h2
      ON h2.location_id = h1.location_id AND h2.poverty_line = 'NEW_2024' AND h2.eicv_round = 7
   WHERE h1.poverty_line = 'NEW_2024' AND h1.eicv_round = 5 AND h2.poverty_rate >= h1.poverty_rate;
  check_it('New line: every district fell from 2017 to 2024', n = 0, n || ' districts did not');

  DBMS_OUTPUT.PUT_LINE('--- the two methods (worked by hand)');
  x := pkg_forecast.predict('LINEAR', 40, 30, 2011, 2014, 2017);
  check_it('LINEAR 40 -> 30, one more gap: 20', x = 20, x);
  x := pkg_forecast.predict('RELATIVE_CHANGE', 40, 30, 2011, 2014, 2017);
  check_it('RELATIVE 40 -> 30 (x 0.75), one more gap: 22.5', x = 22.5, x);
  x := pkg_forecast.predict('LINEAR', 50, 40, 2017, 2024, 2027);
  check_it('LINEAR over 3 of 7 years: 40 - 10 x 3/7 = 35.71', x = 35.71, x);
  x := pkg_forecast.predict('LINEAR', 10, 2, 2011, 2014, 2017);
  check_it('LINEAR is kept at 0 (would be -6)', x = 0, x);
  x := pkg_forecast.predict('RELATIVE_CHANGE', 10, 2, 2011, 2014, 2017);
  check_it('RELATIVE never goes below 0: 2 x 0.2 = 0.4', x = 0.4, x);
  expect_error('Years out of order are refused', -20025,
    'DECLARE r NUMBER; BEGIN r := pkg_forecast.predict(''LINEAR'', 40, 30, 2014, 2011, 2017); END;');
  expect_error('An unknown method is refused', -20025,
    'DECLARE r NUMBER; BEGIN r := pkg_forecast.predict(''GUESS'', 40, 30, 2011, 2014, 2017); END;');

  DBMS_OUTPUT.PUT_LINE('--- run_forecast: roles, backtest, selection');
  pkg_security.login('t6_auditor', l_pw2);
  expect_error('An AUDITOR cannot run the forecast', -20012, 'pkg_forecast.run_forecast;');
  pkg_security.login('t6_analyst', l_pw1);
  pkg_forecast.run_forecast;
  SELECT SUM(CASE WHEN is_backtest = 'Y' THEN 1 ELSE 0 END), SUM(CASE WHEN is_backtest = 'N' THEN 1 ELSE 0 END)
    INTO n, m FROM poverty_forecast;
  check_it('60 backtest rows and 60 forecast rows (30 x 2 methods)', n = 60 AND m = 60, n || ' and ' || m);
  SELECT MAX(CASE WHEN method = 'LINEAR' THEN mae_points END),
         MAX(CASE WHEN method = 'RELATIVE_CHANGE' THEN mae_points END),
         MAX(CASE WHEN method LIKE 'NO_CHANGE%' THEN mae_points END)
    INTO x, y, m FROM v_forecast_accuracy;
  check_it('MAE as computed outside Oracle (12.22, 10.94)', near(x, 12.22, 0.02) AND near(y, 10.94, 0.02),
           'LINEAR ' || x || ', RELATIVE ' || y);
  check_it('Benchmark "no change" MAE 5.07', near(m, 5.07, 0.01), m || ' (both methods are worse: see metrics.md)');
  SELECT COUNT(DISTINCT method), MAX(method) INTO n, s FROM poverty_forecast WHERE is_selected = 'Y';
  check_it('One method selected: the lower MAE', n = 1 AND s = CASE WHEN y < x THEN 'RELATIVE_CHANGE' ELSE 'LINEAR' END, s);
  SELECT COUNT(*) INTO n FROM poverty_forecast
   WHERE is_selected = 'Y' AND is_backtest = 'N' AND target_year = 2027 AND base_year = 2024;
  check_it('30 forecasts in use: 2024 -> 2027 (D18)', n = 30, n || ' districts');
  SELECT COUNT(*) INTO n FROM poverty_forecast f JOIN poverty_history h
      ON h.location_id = f.location_id AND h.poverty_line = 'OLD_2014' AND h.eicv_round = 5
   WHERE f.is_backtest = 'Y' AND (f.actual_rate <> h.poverty_rate OR ABS(f.forecast_rate - f.actual_rate) <> f.backtest_error);
  check_it('Backtest rows: actual = EICV5 old line, error = |forecast - actual|', n = 0, n || ' wrong');
  SELECT COUNT(*) INTO n FROM audit_log WHERE action = 'FORECAST_RUN' AND username = 't6_analyst' AND action_at >= l_start;
  check_it('The run is audited', n = 1, n || ' row');

  DBMS_OUTPUT.PUT_LINE('--- T6 forecast alerts');
  SELECT COUNT(*) INTO n FROM v_district_forecast
   WHERE forecast_rate > rate_now OR (rate_now - forecast_rate) / (target_year - base_year) < l_stall;
  m := forecast_alerts;
  check_it('One alert for each district rising or stalling', m = n AND m > 0, m || ' alerts, ' || n || ' districts');
  SELECT COUNT(*) INTO n FROM alert WHERE alert_type = 'FORECAST' AND severity = 'WARNING';
  check_it('All of them WARNING: no district is forecast to rise', n = m, n || ' warnings');
  pkg_forecast.run_forecast;
  SELECT COUNT(*) INTO n FROM poverty_forecast;
  check_it('Running again replaces, never duplicates', n = 120 AND forecast_alerts = m, n || ' rows, ' || forecast_alerts || ' alerts');

  SELECT MIN(location_id) INTO l_loc FROM poverty_history WHERE poverty_line = 'NEW_2024' AND mid_year = 2024;
  SELECT poverty_rate INTO x FROM poverty_history WHERE location_id = l_loc AND poverty_line = 'NEW_2024' AND mid_year = 2024;
  INSERT INTO poverty_forecast (location_id, method, base_year, target_year, forecast_rate, is_selected)
  VALUES (l_loc, 'LINEAR', 2024, 2030, LEAST(100, x + 5), 'Y');
  SELECT COUNT(*), MAX(message) INTO n, s FROM alert
   WHERE alert_type = 'FORECAST' AND severity = 'CRITICAL' AND location_id = l_loc;
  check_it('A forecast above today gives a CRITICAL alert', n = 1, SUBSTR(s, 1, 90));
  INSERT INTO poverty_forecast (location_id, method, base_year, target_year, forecast_rate, is_selected)
  VALUES (l_loc, 'RELATIVE_CHANGE', 2024, 2030, LEAST(100, x + 5), 'N');
  SELECT COUNT(*) INTO n FROM alert WHERE alert_type = 'FORECAST' AND location_id = l_loc AND severity = 'CRITICAL';
  check_it('A method that is not selected writes no alert', n = 1, n || ' critical alert');
  ROLLBACK;                                         -- the typed rows and their alert go away

  DBMS_OUTPUT.PUT_LINE('--- live rule change: FORECAST_STALL_PP_YEAR');
  m := forecast_alerts;
  set_stall(1.0);
  pkg_forecast.run_forecast;
  n := forecast_alerts;
  check_it('Stall limit 0.5 -> 1.0 points a year: more warnings', n > m, m || ' -> ' || n || ' alerts');
  set_stall(l_stall);
  pkg_forecast.run_forecast;
  check_it('Limit back: the same alerts as before', forecast_alerts = m, forecast_alerts || ' alerts');
  SELECT COUNT(*) INTO n FROM audit_log
   WHERE table_name = 'SCENARIO_PARAMETER' AND record_key = 'global:FORECAST_STALL_PP_YEAR' AND action_at >= l_start;
  check_it('Both rule changes are in the history', n = 2, n || ' rows');

  pkg_security.logout;
  remove_test_data;
  DBMS_OUTPUT.PUT_LINE('--- result: ' || l_pass || ' PASS, ' || l_fail || ' FAIL');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('STOPPED by an unexpected error: ' || SQLERRM);
    DBMS_OUTPUT.PUT_LINE(DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
    ROLLBACK;
    IF l_stall IS NOT NULL THEN
      set_stall(l_stall);                           -- never leave the rule changed
    END IF;
    pkg_security.logout;
    remove_test_data;
    DBMS_OUTPUT.PUT_LINE('--- so far: ' || l_pass || ' PASS, ' || l_fail || ' FAIL');
END;
/
UNDEFINE admin_pw
EXIT
