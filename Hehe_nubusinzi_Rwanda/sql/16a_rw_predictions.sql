-- Run as HEHE_RW_PROJECT using F5.
-- Predict the next year after the available historical data.
SET SERVEROUTPUT ON
SET VERIFY OFF
SET ECHO OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW.');
    END IF;
END;
/

CREATE OR REPLACE PROCEDURE run_rw_predictions IS
    v_first NUMBER;
    v_last NUMBER;
    v_count NUMBER;
    v_lr NUMBER;
    v_ma NUMBER;
    v_lr_abs NUMBER := 0;
    v_ma_abs NUMBER := 0;
    v_lr_sq NUMBER := 0;
    v_ma_sq NUMBER := 0;
    v_lr_mae NUMBER;
    v_ma_mae NUMBER;
    v_lr_rmse NUMBER;
    v_ma_rmse NUMBER;
    v_lr_selected CHAR(1) := 'N';
    v_ma_selected CHAR(1) := 'N';
    v_tests NUMBER := 0;

    -- Only use observations before the year being predicted.
    FUNCTION linear_prediction(p_year NUMBER) RETURN NUMBER IS
        v_result NUMBER;
    BEGIN
        SELECT REGR_INTERCEPT(consumption_value, observation_year)
               + REGR_SLOPE(consumption_value, observation_year) * p_year
        INTO v_result FROM alcohol_history
        WHERE observation_year < p_year;
        RETURN GREATEST(0, v_result);
    END;

    FUNCTION moving_prediction(p_year NUMBER) RETURN NUMBER IS
        v_result NUMBER;
    BEGIN
        SELECT AVG(consumption_value) INTO v_result
        FROM alcohol_history
        WHERE observation_year BETWEEN p_year - 3 AND p_year - 1;
        RETURN v_result;
    END;
BEGIN
    pkg_rw_security.check_role('ADMIN');
    SELECT MIN(observation_year), MAX(observation_year), COUNT(*)
    INTO v_first, v_last, v_count FROM alcohol_history;
    IF v_count <> 25 OR v_first <> 2000 OR v_last <> 2024 THEN
        RAISE_APPLICATION_ERROR(-20401, 'Expected complete history for 2000-2024.');
    END IF;

    -- Keep existing predictions and their alerts intact.
    SELECT COUNT(*) INTO v_count FROM forecasts;
    IF v_count > 0 THEN
        RAISE_APPLICATION_ERROR(-20402, 'Forecasts already exist. No new forecasts inserted.');
    END IF;

    -- Test on 2020-2024, one year ahead, using earlier actual values only.
    FOR r IN (SELECT observation_year, consumption_value FROM alcohol_history
              WHERE observation_year BETWEEN 2020 AND 2024
              ORDER BY observation_year) LOOP
        v_lr := linear_prediction(r.observation_year);
        v_ma := moving_prediction(r.observation_year);
        v_lr_abs := v_lr_abs + ABS(r.consumption_value - v_lr);
        v_ma_abs := v_ma_abs + ABS(r.consumption_value - v_ma);
        v_lr_sq := v_lr_sq + POWER(r.consumption_value - v_lr, 2);
        v_ma_sq := v_ma_sq + POWER(r.consumption_value - v_ma, 2);
        v_tests := v_tests + 1;
    END LOOP;

    v_lr_mae := v_lr_abs / v_tests;
    v_ma_mae := v_ma_abs / v_tests;
    v_lr_rmse := SQRT(v_lr_sq / v_tests);
    v_ma_rmse := SQRT(v_ma_sq / v_tests);

    -- Select the method with lower RMSE; ties favor moving average.
    IF v_lr_rmse < v_ma_rmse THEN
        v_lr_selected := 'Y';
    ELSE
        v_ma_selected := 'Y';
    END IF;

    -- Use all available history to estimate 2025 (not an observed value).
    v_lr := linear_prediction(v_last + 1);
    v_ma := moving_prediction(v_last + 1);
    INSERT INTO forecasts (forecast_year, model_name, predicted_value, mae, rmse, is_selected)
    VALUES (v_last + 1, 'LINEAR_REGRESSION', v_lr, v_lr_mae, v_lr_rmse, v_lr_selected);
    INSERT INTO forecasts (forecast_year, model_name, predicted_value, mae, rmse, is_selected)
    VALUES (v_last + 1, 'MOVING_AVERAGE', v_ma, v_ma_mae, v_ma_rmse, v_ma_selected);
    DBMS_OUTPUT.PUT_LINE('Both models evaluated on ' || v_tests || ' test years.');
END;
/
SHOW ERRORS PROCEDURE run_rw_predictions
DECLARE
    v_valid NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_valid FROM user_objects
    WHERE object_name = 'RUN_RW_PREDICTIONS' AND object_type = 'PROCEDURE' AND status = 'VALID';
    IF v_valid <> 1 THEN
        RAISE_APPLICATION_ERROR(-20403, 'Prediction procedure did not compile.');
    END IF;
END;
/
ACCEPT admin_pw CHAR PROMPT 'Current admin password: ' HIDE
BEGIN
    pkg_rw_security.login('admin', '&admin_pw');
    run_rw_predictions;
    pkg_rw_security.logout;
    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        pkg_rw_security.logout;
        RAISE;
END;
/
UNDEFINE admin_pw

SELECT forecast_year, model_name, ROUND(predicted_value, 4) AS prediction,
       ROUND(mae, 4) AS mae, ROUND(rmse, 4) AS rmse, is_selected
FROM forecasts ORDER BY model_name;
SELECT COUNT(*) AS forecast_alerts FROM alerts WHERE alert_type = 'FORECAST';
