-- fix_run.sql : re-applies corrected objects and shows compile errors.
-- (Current fix: forecast alerts only for the selected model; re-load forecasts.)
PROMPT ===== recompile corrected objects =====
@@05_triggers.sql
@@11_pkg_prediction_chat.sql
@@12_grants.sql
PROMPT ===== compile errors (should be "no rows selected") =====
SET LINESIZE 200
COLUMN text FORMAT A120
SELECT name, type, line, position, text FROM user_errors ORDER BY name, sequence;
SELECT object_type, object_name FROM user_objects WHERE status = 'INVALID';
PROMPT ===== reload forecasts =====
@@15_predictions_data.sql
SELECT alert_type, status, COUNT(*) n FROM risk_alerts GROUP BY alert_type, status ORDER BY 1, 2;
