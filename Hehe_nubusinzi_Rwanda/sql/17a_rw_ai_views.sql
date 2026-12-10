-- Run as HEHE_RW_PROJECT using F5.
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW.');
    END IF;
END;
/

-- Prediction results only, without account or respondent information.
CREATE OR REPLACE VIEW vw_rw_ai_forecasts AS
SELECT forecast_year, model_name, predicted_value, mae, rmse, is_selected
FROM forecasts
WITH READ ONLY;

-- Aggregate monitoring results, without warning messages or user IDs.
CREATE OR REPLACE VIEW vw_rw_ai_alert_summary AS
SELECT alert_type, status, COUNT(*) AS total_alerts
FROM alerts
GROUP BY alert_type, status
WITH READ ONLY;

SELECT * FROM vw_rw_ai_forecasts ORDER BY forecast_year, model_name;
SELECT * FROM vw_rw_ai_alert_summary ORDER BY alert_type, status;
SELECT COUNT(*) AS approved_views FROM user_views
WHERE view_name IN ('VW_RW_DISTRICT_STATS', 'VW_RW_AGE_STATS',
    'VW_RW_GENDER_STATS', 'VW_RW_RESIDENCE_STATS', 'VW_RW_HISTORY_STATS',
    'VW_RW_WEIGHTED_STATS', 'VW_RW_AI_FORECASTS', 'VW_RW_AI_ALERT_SUMMARY');
