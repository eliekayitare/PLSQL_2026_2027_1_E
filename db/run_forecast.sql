-- Phase 6: district poverty forecast. Backtest of the two methods, the selected method's
-- 2027 forecast per district, and the alerts trigger T6 wrote from it.
-- Needs an ANALYST (or ADMIN) and the poverty history (07_seed/06_poverty_history.sql).
-- Run as URUGO from the db folder:  sqlplus urugo@localhost:1521/XEPDB1 '@run_forecast.sql'
SET SERVEROUTPUT ON FEEDBACK OFF VERIFY OFF LINESIZE 200 PAGESIZE 100
ACCEPT a_user CHAR DEFAULT 'bonny' PROMPT 'Analyst username [bonny]: '
ACCEPT a_pw   CHAR PROMPT 'Password: ' HIDE

PROMPT ===== 1. Run: backtest, select the method, forecast 2027
WHENEVER SQLERROR EXIT SQL.SQLCODE
BEGIN
  pkg_security.login('&a_user', '&a_pw');
  pkg_forecast.run_forecast;
END;
/
WHENEVER SQLERROR CONTINUE
UNDEFINE a_pw

PROMPT
PROMPT ===== 2. Backtest: EICV3 + EICV4 predict EICV5 (old poverty line), error in points
COLUMN method FORMAT A22
SELECT method, districts, mae_points, rmse_points, max_error_points, is_selected
  FROM v_forecast_accuracy ORDER BY mae_points;

PROMPT ===== 3. Forecast 2027 (new poverty line, from EICV5 re-modelled and EICV7), worst first
COLUMN district FORMAT A12
COLUMN method   FORMAT A16
COLUMN alert    FORMAT A8
SELECT district, rate_now AS rate_2024, forecast_rate AS forecast_2027, other_method_rate AS other_method,
       fall_per_year, alert
  FROM v_district_forecast ORDER BY forecast_rate DESC;

PROMPT ===== 4. Alerts written by trigger T6
COLUMN severity FORMAT A9
COLUMN message  FORMAT A120
SELECT severity, message FROM alert WHERE alert_type = 'FORECAST' ORDER BY severity, message;

PROMPT ===== 5. Audit
COLUMN new_value FORMAT A150
SELECT username, new_value FROM audit_log WHERE action = 'FORECAST_RUN' ORDER BY audit_id DESC FETCH FIRST 1 ROW ONLY;

BEGIN pkg_security.logout; END;
/
EXIT
