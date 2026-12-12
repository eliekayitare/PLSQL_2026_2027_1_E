-- 11_pkg_predict.sql  (run in the wildlife connection, with F5)
-- Q5: how many strikes can we expect next month? Two methods, compared on the same test year.
--   Method 1 MOVING_AVG : average of the same month in the 3 previous years
--   Method 2 REGRESSION : straight trend line through the same month in the 10 previous years
--                         (Oracle's REGR_SLOPE and REGR_INTERCEPT)
-- Test period: Sep 2025 to Aug 2026 (the last 12 complete months).

-- An index on the date makes "count the strikes in one month" fast (it is called many times)
CREATE INDEX ix_strikes_date ON strikes(strike_date);

-- A whole-country forecast alert has no airport, so the airport becomes optional
ALTER TABLE risk_alerts DROP CONSTRAINT nn_alerts_airport;

CREATE OR REPLACE PACKAGE pkg_predict AS
    c_test_start  CONSTANT DATE := DATE '2025-09-01';
    c_test_end    CONSTANT DATE := DATE '2026-08-01';   -- last complete month

    -- p_airport NULL = whole country
    FUNCTION actual_strikes(p_month IN DATE, p_airport IN VARCHAR2 DEFAULT NULL) RETURN NUMBER;
    FUNCTION predict_moving_avg(p_month IN DATE, p_airport IN VARCHAR2 DEFAULT NULL) RETURN NUMBER;
    FUNCTION predict_regression(p_month IN DATE, p_airport IN VARCHAR2 DEFAULT NULL) RETURN NUMBER;

    -- Safety Analyst actions
    PROCEDURE evaluate_methods(p_user_id IN NUMBER);
    PROCEDURE forecast_next_months(p_user_id IN NUMBER, p_months IN NUMBER DEFAULT 6);
END pkg_predict;
/

CREATE OR REPLACE PACKAGE BODY pkg_predict AS

    FUNCTION actual_strikes(p_month IN DATE, p_airport IN VARCHAR2 DEFAULT NULL) RETURN NUMBER IS
        l_count NUMBER;
    BEGIN
        SELECT COUNT(*) INTO l_count
        FROM   strikes
        WHERE  strike_date >= TRUNC(p_month, 'MM')
        AND    strike_date <  ADD_MONTHS(TRUNC(p_month, 'MM'), 1)
        AND    (p_airport IS NULL OR airport_id = p_airport);
        RETURN l_count;
    END actual_strikes;

    -- Method 1: same month, 3 years back, averaged
    FUNCTION predict_moving_avg(p_month IN DATE, p_airport IN VARCHAR2 DEFAULT NULL) RETURN NUMBER IS
    BEGIN
        RETURN ROUND(( actual_strikes(ADD_MONTHS(p_month, -12), p_airport)
                     + actual_strikes(ADD_MONTHS(p_month, -24), p_airport)
                     + actual_strikes(ADD_MONTHS(p_month, -36), p_airport) ) / 3, 1);
    END predict_moving_avg;

    -- Method 2: trend line through the same month of the 10 previous years
    FUNCTION predict_regression(p_month IN DATE, p_airport IN VARCHAR2 DEFAULT NULL) RETURN NUMBER IS
        l_year       NUMBER := EXTRACT(YEAR  FROM p_month);
        l_mon        NUMBER := EXTRACT(MONTH FROM p_month);
        l_slope      NUMBER;
        l_intercept  NUMBER;
    BEGIN
        SELECT REGR_SLOPE(cnt, yr), REGR_INTERCEPT(cnt, yr)
        INTO   l_slope, l_intercept
        FROM  (SELECT EXTRACT(YEAR FROM strike_date) AS yr, COUNT(*) AS cnt
               FROM   strikes
               WHERE  EXTRACT(MONTH FROM strike_date) = l_mon
               AND    EXTRACT(YEAR  FROM strike_date) BETWEEN l_year - 10 AND l_year - 1
               AND    (p_airport IS NULL OR airport_id = p_airport)
               GROUP  BY EXTRACT(YEAR FROM strike_date));

        IF l_slope IS NULL THEN
            RETURN 0;                              -- not enough history
        END IF;
        RETURN GREATEST(0, ROUND(l_intercept + l_slope * l_year, 1));   -- y = a + b * year
    END predict_regression;

    ------------------------------------------------------------------
    -- Compare both methods on the test year and store every guess
    ------------------------------------------------------------------
    PROCEDURE evaluate_methods(p_user_id IN NUMBER) IS
        l_month    DATE := c_test_start;
        l_actual   NUMBER;
        l_ma       NUMBER;
        l_reg      NUMBER;
        l_err_ma   NUMBER := 0;
        l_err_reg  NUMBER := 0;
        l_n        NUMBER := 0;
    BEGIN
        pkg_security.check_access(p_user_id, 'RUN_PREDICTION');

        DELETE FROM strike_predictions
        WHERE  airport_id IS NULL AND target_month BETWEEN c_test_start AND c_test_end;

        DBMS_OUTPUT.PUT_LINE(RPAD('MONTH', 10) || LPAD('ACTUAL', 8) || LPAD('MOV_AVG', 10) || LPAD('REGRESSION', 12));
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 40, '-'));

        WHILE l_month <= c_test_end LOOP
            l_actual := actual_strikes(l_month);
            l_ma     := predict_moving_avg(l_month);
            l_reg    := predict_regression(l_month);

            INSERT INTO strike_predictions (airport_id, target_month, method, predicted_count, actual_count)
            VALUES (NULL, l_month, 'MOVING_AVG', l_ma, l_actual);
            INSERT INTO strike_predictions (airport_id, target_month, method, predicted_count, actual_count)
            VALUES (NULL, l_month, 'REGRESSION', l_reg, l_actual);

            l_err_ma  := l_err_ma  + ABS(l_actual - l_ma);
            l_err_reg := l_err_reg + ABS(l_actual - l_reg);
            l_n       := l_n + 1;

            DBMS_OUTPUT.PUT_LINE(RPAD(TO_CHAR(l_month, 'Mon YYYY'), 10) || LPAD(l_actual, 8)
                                 || LPAD(ROUND(l_ma), 10) || LPAD(ROUND(l_reg), 12));
            l_month := ADD_MONTHS(l_month, 1);
        END LOOP;
        COMMIT;

        DBMS_OUTPUT.PUT_LINE(RPAD('-', 40, '-'));
        DBMS_OUTPUT.PUT_LINE('Mean absolute error (MAE), lower is better:');
        DBMS_OUTPUT.PUT_LINE('  MOVING_AVG  ' || ROUND(l_err_ma / l_n, 1) || ' strikes per month');
        DBMS_OUTPUT.PUT_LINE('  REGRESSION  ' || ROUND(l_err_reg / l_n, 1) || ' strikes per month');
        DBMS_OUTPUT.PUT_LINE('Winner: ' || CASE WHEN l_err_reg <= l_err_ma THEN 'REGRESSION' ELSE 'MOVING_AVG' END);
    END evaluate_methods;

    ------------------------------------------------------------------
    -- Forecast the coming months with the winning method, and warn
    ------------------------------------------------------------------
    PROCEDURE forecast_next_months(p_user_id IN NUMBER, p_months IN NUMBER DEFAULT 6) IS
        l_winner   strike_predictions.method%TYPE;
        l_month    DATE;
        l_value    NUMBER;
    BEGIN
        pkg_security.check_access(p_user_id, 'RUN_PREDICTION');

        -- The winner is the method with the lower average error in the test year
        SELECT method INTO l_winner
        FROM  (SELECT method, AVG(ABS(actual_count - predicted_count)) AS mae
               FROM   strike_predictions
               WHERE  airport_id IS NULL AND actual_count IS NOT NULL
               GROUP  BY method
               ORDER  BY mae)
        FETCH FIRST 1 ROWS ONLY;

        DELETE FROM strike_predictions WHERE airport_id IS NULL AND actual_count IS NULL;

        DBMS_OUTPUT.PUT_LINE('Forecast with ' || l_winner || ' (the method with the lower error)');
        DBMS_OUTPUT.PUT_LINE(RPAD('MONTH', 10) || LPAD('EXPECTED STRIKES', 18));
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 40, '-'));

        FOR i IN 1 .. p_months LOOP
            l_month := ADD_MONTHS(c_test_end, i);
            l_value := CASE l_winner WHEN 'REGRESSION' THEN predict_regression(l_month)
                                     ELSE predict_moving_avg(l_month) END;

            INSERT INTO strike_predictions (airport_id, target_month, method, predicted_count)
            VALUES (NULL, l_month, l_winner, l_value);

            -- Use the prediction: warn when a month is expected to be busy
            IF l_value > pkg_rules.c_forecast_alert THEN
                INSERT INTO risk_alerts (airport_id, alert_type, message)
                VALUES (NULL, 'FORECAST_HIGH',
                        'About ' || ROUND(l_value) || ' strikes expected in ' || TO_CHAR(l_month, 'Mon YYYY')
                        || ' (limit ' || pkg_rules.c_forecast_alert || '). Increase wildlife patrols.');
                DBMS_OUTPUT.PUT_LINE(RPAD(TO_CHAR(l_month, 'Mon YYYY'), 10) || LPAD(ROUND(l_value), 18) || '   <- ALERT');
            ELSE
                DBMS_OUTPUT.PUT_LINE(RPAD(TO_CHAR(l_month, 'Mon YYYY'), 10) || LPAD(ROUND(l_value), 18));
            END IF;
        END LOOP;
        COMMIT;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20040, 'Run pkg_predict.evaluate_methods first, so the system knows which method is better.');
    END forecast_next_months;

END pkg_predict;
/

-- How to run it (as analyst_sam, user 4):
-- SET SERVEROUTPUT ON
-- EXEC pkg_predict.evaluate_methods(4);
-- EXEC pkg_predict.forecast_next_months(4);
-- SELECT alert_type, message FROM risk_alerts WHERE alert_type = 'FORECAST_HIGH';
-- Same forecast for one airport, e.g. Denver:
-- SELECT pkg_predict.predict_regression(DATE '2026-09-01', 'KDEN') FROM dual;
