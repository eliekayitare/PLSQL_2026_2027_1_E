-- ===========================================
-- SCRIPT  : 13_pkg_prediction.sql
-- Phase   : 6 - prediction: next week's rides per station, two methods compared
-- Objects : pkg_prediction, trg_predictions_alert (T7), v_prediction_vs_actual, v_forecast_next_week
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET TIMING ON

-- ===========================================
-- PACKAGE : pkg_prediction
-- Phase   : 6 - moving average vs linear regression, backtest, forecast
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
CREATE OR REPLACE PACKAGE pkg_prediction AS
    c_train_from   CONSTANT DATE        := DATE '2026-09-01';
    c_test_from    CONSTANT DATE        := DATE '2026-09-24';   -- backtest: 24 to 30 Sept
    c_data_to      CONSTANT DATE        := DATE '2026-10-01';   -- first day without data
    c_horizon      CONSTANT PLS_INTEGER := 7;                   -- forecast 1 to 7 Oct
    c_alert_factor CONSTANT NUMBER      := 3;                   -- T7: rides >= 3 x docks

    FUNCTION  get_best_method RETURN VARCHAR2;
    FUNCTION  mae(p_method IN VARCHAR2) RETURN NUMBER;
    PROCEDURE run_prediction;
    PROCEDURE print_report;
END pkg_prediction;
/

CREATE OR REPLACE PACKAGE BODY pkg_prediction AS
    -- private: winner of the backtest, read by trigger T7
    g_best VARCHAR2(15) := 'MOVING_AVG';

    FUNCTION get_best_method RETURN VARCHAR2 IS
    BEGIN
        RETURN g_best;
    END get_best_method;

    FUNCTION mae(p_method IN VARCHAR2) RETURN NUMBER IS
        v_mae NUMBER;
    BEGIN
        SELECT ROUND(AVG(ABS(predicted_rides - actual_rides)), 2)
        INTO   v_mae
        FROM   predictions
        WHERE  method = p_method
        AND    actual_rides IS NOT NULL;
        RETURN v_mae;
    END mae;

    -- private: trains both methods on the days before p_cut and predicts
    -- p_days days from p_from. Days with no ride count as 0.
    PROCEDURE predict(p_cut IN DATE, p_from IN DATE, p_days IN PLS_INTEGER) IS
    BEGIN
        INSERT INTO predictions (station_id, target_date, method, predicted_rides, actual_rides)
        WITH cal AS (
            SELECT c_train_from + LEVEL - 1 AS d
            FROM   dual
            CONNECT BY LEVEL <= c_data_to - c_train_from
        ), stn AS (
            SELECT DISTINCT station_id FROM v_station_daily_flow
        ), daily AS (
            SELECT s.station_id, c.d, NVL(f.departures, 0) AS rides
            FROM   stn s
            CROSS JOIN cal c
            LEFT JOIN v_station_daily_flow f
                   ON f.station_id = s.station_id AND f.trip_date = c.d
        ), model AS (
            SELECT station_id,
                   AVG(CASE WHEN d >= p_cut - 7 THEN rides END) AS ma7,
                   REGR_SLOPE(rides, d - c_train_from)          AS slope,
                   REGR_INTERCEPT(rides, d - c_train_from)      AS intercept
            FROM   daily
            WHERE  d < p_cut
            GROUP  BY station_id
        ), targets AS (
            SELECT p_from + LEVEL - 1 AS d
            FROM   dual
            CONNECT BY LEVEL <= p_days
        ), methods AS (
            SELECT 'MOVING_AVG' AS method FROM dual
            UNION ALL
            SELECT 'LINEAR_REG' FROM dual
        )
        SELECT m.station_id,
               t.d,
               x.method,
               ROUND(GREATEST(0,
                     CASE x.method
                         WHEN 'MOVING_AVG' THEN m.ma7
                         ELSE NVL(m.intercept + m.slope * (t.d - c_train_from), m.ma7)
                     END), 2),
               a.rides                                   -- NULL for future days
        FROM   model m
        CROSS JOIN targets t
        CROSS JOIN methods x
        LEFT JOIN daily a ON a.station_id = m.station_id AND a.d = t.d;
    END predict;

    PROCEDURE run_prediction IS
    BEGIN
        -- close last run's demand alerts and start clean
        UPDATE station_alerts
        SET    is_resolved = 'Y'
        WHERE  alert_type = 'HIGH_DEMAND'
        AND    is_resolved = 'N';

        DELETE FROM predictions;

        -- 1. backtest: train on 1-23 Sept, predict 24-30 Sept, compare with actual
        predict(c_test_from, c_test_from, c_data_to - c_test_from);

        -- 2. the method with the lower MAE wins
        g_best := CASE WHEN mae('LINEAR_REG') < mae('MOVING_AVG')
                       THEN 'LINEAR_REG' ELSE 'MOVING_AVG' END;

        -- 3. forecast: train on all of September, predict 1-7 Oct (T7 fires here)
        predict(c_data_to, c_data_to, c_horizon);

        COMMIT;
        print_report;
    END run_prediction;

    PROCEDURE print_report IS
        CURSOR c_methods IS
            SELECT method,
                   COUNT(*)                                                    AS predictions,
                   ROUND(AVG(ABS(predicted_rides - actual_rides)), 2)          AS mae,
                   ROUND(SQRT(AVG(POWER(predicted_rides - actual_rides, 2))), 2) AS rmse,
                   ROUND(SUM(predicted_rides))                                 AS predicted_total,
                   SUM(actual_rides)                                           AS actual_total
            FROM   predictions
            WHERE  actual_rides IS NOT NULL
            GROUP  BY method
            ORDER  BY mae;

        CURSOR c_top(p_method VARCHAR2) IS
            SELECT s.station_name, s.capacity,
                   ROUND(SUM(p.predicted_rides)) AS week_rides,
                   ROUND(MAX(p.predicted_rides)) AS max_day
            FROM   predictions p
            JOIN   stations s ON s.station_id = p.station_id
            WHERE  p.method = p_method
            AND    p.actual_rides IS NULL
            GROUP  BY s.station_name, s.capacity
            ORDER  BY week_rides DESC
            FETCH FIRST 10 ROWS ONLY;

        v_best   VARCHAR2(15);
        v_alerts PLS_INTEGER;
        v_total  NUMBER;
    BEGIN
        v_best := CASE WHEN mae('LINEAR_REG') < mae('MOVING_AVG')
                       THEN 'LINEAR_REG' ELSE 'MOVING_AVG' END;

        DBMS_OUTPUT.PUT_LINE('==========================================================');
        DBMS_OUTPUT.PUT_LINE(' BIKEFLOW PREDICTION REPORT');
        DBMS_OUTPUT.PUT_LINE('==========================================================');
        DBMS_OUTPUT.PUT_LINE('Backtest: trained on 01-23 Sept, predicted 24-30 Sept');
        DBMS_OUTPUT.PUT_LINE(RPAD('Method', 12) || LPAD('MAE', 8) || LPAD('RMSE', 8) ||
                             LPAD('Predicted', 12) || LPAD('Actual', 10));
        FOR r IN c_methods LOOP
            DBMS_OUTPUT.PUT_LINE(RPAD(r.method, 12) || LPAD(r.mae, 8) || LPAD(r.rmse, 8) ||
                                 LPAD(r.predicted_total, 12) || LPAD(r.actual_total, 10));
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Winner (lowest MAE): ' || v_best);
        DBMS_OUTPUT.PUT_LINE('----------------------------------------------------------');

        SELECT ROUND(SUM(predicted_rides)) INTO v_total
        FROM   predictions
        WHERE  method = v_best AND actual_rides IS NULL;

        DBMS_OUTPUT.PUT_LINE('Forecast 01-07 Oct with ' || v_best || ': ' || v_total || ' rides in total');
        DBMS_OUTPUT.PUT_LINE('Top 10 stations next week:');
        FOR r IN c_top(v_best) LOOP
            DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.station_name, 45) ||
                                 LPAD(r.week_rides, 6) || ' rides | max ' ||
                                 LPAD(r.max_day, 4) || '/day | ' || r.capacity || ' docks');
        END LOOP;

        SELECT COUNT(*) INTO v_alerts
        FROM   station_alerts
        WHERE  alert_type = 'HIGH_DEMAND' AND is_resolved = 'N';

        DBMS_OUTPUT.PUT_LINE('----------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('HIGH_DEMAND alerts open (rides >= ' || c_alert_factor ||
                             ' x docks): ' || v_alerts || ' (T7)');
    END print_report;
END pkg_prediction;
/

-- ===========================================
-- TRIGGER : trg_predictions_alert
-- Table   : PREDICTIONS
-- Timing  : AFTER | Level: ROW (with WHEN)
-- Events  : INSERT
-- Rules   : T7 warn managers when a station is predicted to be overloaded
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
-- Note: it does not read PREDICTIONS (that would be a mutating table);
-- the winning method comes from a package variable set before the forecast.
CREATE OR REPLACE TRIGGER trg_predictions_alert
AFTER INSERT ON predictions
FOR EACH ROW
WHEN (NEW.actual_rides IS NULL)
DECLARE
    v_capacity stations.capacity%TYPE;
    v_name     stations.station_name%TYPE;
    v_open     PLS_INTEGER;
BEGIN
    IF :NEW.method <> pkg_prediction.get_best_method THEN
        RETURN;
    END IF;

    SELECT capacity, station_name INTO v_capacity, v_name
    FROM   stations
    WHERE  station_id = :NEW.station_id;

    IF :NEW.predicted_rides >= pkg_prediction.c_alert_factor * v_capacity THEN
        SELECT COUNT(*) INTO v_open
        FROM   station_alerts
        WHERE  station_id  = :NEW.station_id
        AND    alert_type  = 'HIGH_DEMAND'
        AND    is_resolved = 'N';

        IF v_open = 0 THEN
            INSERT INTO station_alerts (station_id, alert_type, message)
            VALUES (:NEW.station_id, 'HIGH_DEMAND',
                    v_name || ': ' || ROUND(:NEW.predicted_rides) || ' rides predicted on ' ||
                    TO_CHAR(:NEW.target_date, 'DD-Mon') || ' for ' || v_capacity ||
                    ' docks - move bikes in before');
        END IF;
    END IF;
END trg_predictions_alert;
/

-- ===========================================
-- VIEWS for charts, AI and managers
-- ===========================================
CREATE OR REPLACE VIEW v_prediction_vs_actual AS
SELECT target_date,
       method,
       ROUND(SUM(predicted_rides)) AS predicted_rides,
       SUM(actual_rides)           AS actual_rides
FROM   predictions
WHERE  actual_rides IS NOT NULL
GROUP  BY target_date, method;

CREATE OR REPLACE VIEW v_forecast_next_week AS
SELECT s.station_id,
       s.station_name,
       s.capacity,
       p.target_date,
       p.method,
       p.predicted_rides
FROM   predictions p
JOIN   stations s ON s.station_id = p.station_id
WHERE  p.actual_rides IS NULL;

-- compile check: must return no rows
SELECT name, type, line, text
FROM   user_errors
WHERE  name IN ('PKG_PREDICTION', 'TRG_PREDICTIONS_ALERT')
ORDER  BY name, sequence;

-- run it
BEGIN
    pkg_prediction.run_prediction;
END;
/

-- evidence: system total per day, both methods vs actual
SELECT target_date, method, predicted_rides, actual_rides,
       predicted_rides - actual_rides AS error
FROM   v_prediction_vs_actual
ORDER  BY target_date, method;

-- the warnings managers see
SELECT alert_id, station_id, message
FROM   station_alerts
WHERE  alert_type = 'HIGH_DEMAND' AND is_resolved = 'N'
ORDER  BY alert_id
FETCH FIRST 10 ROWS ONLY;