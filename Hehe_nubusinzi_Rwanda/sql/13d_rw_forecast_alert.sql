-- Run as HEHE_RW_PROJECT using F5.
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW.');
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_rw_forecast_alert
AFTER INSERT OR UPDATE ON forecasts
FOR EACH ROW
DECLARE
    v_id NUMBER;
    v_limit NUMBER;
BEGIN
    IF :NEW.is_selected = 'Y' THEN
        SELECT threshold_id, threshold_value INTO v_id, v_limit
        FROM thresholds
        WHERE threshold_name = 'NATIONAL_CONSUMPTION';

        IF :NEW.predicted_value > v_limit THEN
            BEGIN
                INSERT INTO alerts (forecast_id, threshold_id,
                    measured_value, threshold_at_alert, alert_type)
                VALUES (:NEW.forecast_id, v_id,
                    :NEW.predicted_value, v_limit, 'FORECAST');
            EXCEPTION
                WHEN DUP_VAL_ON_INDEX THEN NULL; -- Keep the original alert.
            END;
        END IF;
    END IF;
END;
/
SHOW ERRORS TRIGGER trg_rw_forecast_alert

SELECT object_name, status FROM user_objects
WHERE object_name = 'TRG_RW_FORECAST_ALERT'
AND object_type = 'TRIGGER';

SELECT COUNT(*) AS forecast_alerts
FROM alerts WHERE alert_type = 'FORECAST';
