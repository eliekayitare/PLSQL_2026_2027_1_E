-- fix_run.sql : re-applies corrected objects and shows compile errors.
-- (Current fix: the forecast warning level is now worked out in PL/SQL by
--  PKG_PREDICTION.weekly_threshold; the forecasts are reloaded with it.)
PROMPT ===== recompile corrected objects =====
@@11_pkg_prediction_chat.sql
@@12_grants.sql
PROMPT ===== compile errors (should be "no rows selected") =====
SET LINESIZE 200
COLUMN text FORMAT A120
SELECT name, type, line, position, text FROM user_errors ORDER BY name, sequence;
SELECT object_type, object_name FROM user_objects WHERE status = 'INVALID';
PROMPT ===== reload forecasts (thresholds computed in PL/SQL) =====
@@15_predictions_data.sql
SELECT alert_type, status, COUNT(*) n FROM risk_alerts GROUP BY alert_type, status ORDER BY 1, 2;
