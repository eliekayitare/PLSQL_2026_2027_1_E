-- 15b_test_forecast.sql : run the forecast, then prove the alert trigger
SET SERVEROUTPUT ON SIZE UNLIMITED

-- Part 1: a ranger may not run a forecast (expect: blocked)
BEGIN
  pkg_forecast.run_forecast('ranger1', 2026, FALSE);
  DBMS_OUTPUT.PUT_LINE('ranger1 forecast: ALLOWED (wrong)');
EXCEPTION WHEN OTHERS THEN
  DBMS_OUTPUT.PUT_LINE('ranger1 forecast: BLOCKED');
END;
/

-- Part 2: the admin runs it for real and saves it
BEGIN
  pkg_forecast.run_forecast('admin1', 2026);
END;
/

SELECT method, mae, chosen FROM forecast_runs ORDER BY run_id;

-- Part 3: raise one threshold very high, rerun, and watch the alert appear
-- (nothing is saved: the block ends with a rollback)
DECLARE
  v_msg VARCHAR2(500);
BEGIN
  pkg_wildlife_actions.set_threshold('admin1', 'Gorilla beringei', 1000, 'YEAR', FALSE);
  pkg_forecast.run_forecast('admin1', 2026, FALSE);
  SELECT MAX(message) INTO v_msg FROM alerts
   WHERE alert_type = 'LOW_FORECAST' AND status = 'OPEN';
  DBMS_OUTPUT.PUT_LINE('ALERT: ' || NVL(v_msg, '(none, wrong)'));
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Rolled back: threshold and alert are back as before');
END;
/
