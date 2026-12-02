-- =====================================================================
-- JetTurn analytical queries.
-- Run after 06_views_and_prediction.sql. Each section = one question.
-- Export each result grid to CSV using the right-click menu for charts.
-- =====================================================================

SET SERVEROUTPUT ON;

PROMPT ============ Q1: Delay rate by hour of day ============
SELECT * FROM v_delay_by_hour ORDER BY hour_of_day;

PROMPT ============ Q2: Delay variance by aircraft type ============
SELECT * FROM v_delay_by_aircraft_type ORDER BY delay_pct DESC;

PROMPT ============ Q3: On-time rate by shift ============
SELECT * FROM v_ontime_by_shift ORDER BY ontime_pct DESC;

PROMPT ============ Q4: Delay rate by day of week ============
SELECT * FROM v_delay_by_dow ORDER BY day_of_week;

PROMPT ============ Q5: Top 10 worst-performing routes ============
SELECT * FROM v_delay_by_route;

PROMPT ============ PREDICTION METHOD COMPARISON ============
SELECT * FROM v_prediction_accuracy;

PROMPT ============ Prediction demo - call check_delay_risk on 5 flights ============
BEGIN
  jetturn_session.login('hornella_admin', 'pass123');
  check_delay_risk(1);
  check_delay_risk(500);
  check_delay_risk(5000);
  check_delay_risk(50000);
  check_delay_risk(94000);
END;
/

PROMPT ============ Alerts created by high-risk predictions ============
SELECT alert_type, flight_id, priority, message, created_at
FROM   alerts WHERE alert_type = 'HIGH_DELAY_RISK'
ORDER  BY created_at DESC FETCH FIRST 10 ROWS ONLY;
