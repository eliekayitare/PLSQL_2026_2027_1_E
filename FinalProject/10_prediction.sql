-- SLLPAS: Step 10 - Monthly claims forecasting
-- Run in SQL Developer as SLLPAS_PROJECT (F5), after 08_analysis.sql.
-- Uses 10 airports with complete 2015 data. No tables are recreated.
-- AUTHOR: Benitha SINGIZWA || ID: 27908
SET SERVEROUTPUT ON SIZE UNLIMITED

CREATE OR REPLACE PACKAGE pkg_prediction AS
  PROCEDURE run_forecast(p_user_id IN NUMBER);
END pkg_prediction;
/

CREATE OR REPLACE PACKAGE BODY pkg_prediction AS

  -- For each target month, use ONLY earlier months (no future-data leakage).
  FUNCTION estimate(p_airport VARCHAR2, p_month DATE, p_method VARCHAR2)
    RETURN NUMBER
  IS
    v_result NUMBER;
  BEGIN
    IF p_method = 'MOVING_AVG' THEN
      -- Include zero-claim months, even when no row was stored for them.
      SELECT AVG(NVL(s.claim_count, 0)) INTO v_result
      FROM (SELECT ADD_MONTHS(p_month, -LEVEL) AS m
            FROM dual CONNECT BY LEVEL <= 3) calendar
      LEFT JOIN monthly_claim_stats s
        ON s.airport_code = p_airport AND s.month_start = calendar.m;
    ELSIF p_method = 'LINEAR_REG' THEN
      -- Regression using the 24 preceding months, including zero months.
      -- X = month offset from a fixed origin; Y = claim count.
      SELECT REGR_INTERCEPT(NVL(s.claim_count, 0),
                            MONTHS_BETWEEN(calendar.m, DATE '2010-01-01'))
             + REGR_SLOPE(NVL(s.claim_count, 0),
                          MONTHS_BETWEEN(calendar.m, DATE '2010-01-01'))
               * MONTHS_BETWEEN(p_month, DATE '2010-01-01')
        INTO v_result
      FROM (SELECT ADD_MONTHS(p_month, -LEVEL) AS m
            FROM dual CONNECT BY LEVEL <= 24) calendar
      LEFT JOIN monthly_claim_stats s
        ON s.airport_code = p_airport AND s.month_start = calendar.m;
    ELSE
      RAISE_APPLICATION_ERROR(-20071, 'Unknown prediction method');
    END IF;

    RETURN ROUND(GREATEST(0, NVL(v_result, 0)), 2);
  END estimate;

  PROCEDURE run_forecast(p_user_id IN NUMBER) IS
    v_sum_error NUMBER;
    v_actual NUMBER;
    v_prediction NUMBER;
    v_mae NUMBER;
    v_best VARCHAR2(20);
    v_ma NUMBER;
    v_lr NUMBER;
    v_airports NUMBER := 0;
  BEGIN
    pkg_security.check_access(p_user_id, 'RUN_FORECAST');

    -- Repeatable: replace only the evaluations for these demo airports.
    FOR a IN (
      SELECT airport_code FROM monthly_claim_stats
      WHERE month_start >= DATE '2015-01-01'
        AND month_start < DATE '2016-01-01'
        AND airport_code IN ('JFK','LAX','MIA','MCO','EWR',
                             'ATL','ORD','BOS','SEA','LAS')
      GROUP BY airport_code
      HAVING COUNT(*) = 12
      ORDER BY airport_code
    ) LOOP
      v_airports := v_airports + 1;
      DELETE FROM prediction_eval WHERE airport_code = a.airport_code;

      FOR method_row IN (SELECT 'MOVING_AVG' AS method FROM dual
                         UNION ALL SELECT 'LINEAR_REG' FROM dual) LOOP
        v_sum_error := 0;
        FOR n IN 1..12 LOOP
          SELECT claim_count INTO v_actual FROM monthly_claim_stats
           WHERE airport_code = a.airport_code
             AND month_start = ADD_MONTHS(DATE '2015-01-01', n-1);
          v_prediction := estimate(a.airport_code,
                                    ADD_MONTHS(DATE '2015-01-01', n-1),
                                    method_row.method);
          v_sum_error := v_sum_error + ABS(v_actual - v_prediction);
        END LOOP;
        v_mae := ROUND(v_sum_error / 12, 2);
        INSERT INTO prediction_eval(airport_code, method, test_months, mae)
        VALUES(a.airport_code, method_row.method, 12, v_mae);
      END LOOP;

      -- January 2016 forecasts: one row per method, safely rerunnable.
      v_ma := estimate(a.airport_code, DATE '2016-01-01', 'MOVING_AVG');
      v_lr := estimate(a.airport_code, DATE '2016-01-01', 'LINEAR_REG');

      MERGE INTO predictions p
      USING (SELECT a.airport_code AS airport_code,
                    DATE '2016-01-01' AS target_month,
                    'MOVING_AVG' AS method, v_ma AS predicted_count FROM dual
             UNION ALL
             SELECT a.airport_code, DATE '2016-01-01',
                    'LINEAR_REG', v_lr FROM dual) x
      ON (p.airport_code = x.airport_code AND p.target_month = x.target_month
          AND p.method = x.method)
      WHEN MATCHED THEN UPDATE SET p.predicted_count = x.predicted_count
      WHEN NOT MATCHED THEN
        INSERT (airport_code, target_month, method, predicted_count)
        VALUES (x.airport_code, x.target_month, x.method, x.predicted_count);

      DBMS_OUTPUT.PUT_LINE('Completed: ' || a.airport_code);
    END LOOP;

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Prediction finished for ' || v_airports || ' airports.');
    DBMS_OUTPUT.PUT_LINE('Check PREDICTION_EVAL and PREDICTIONS for results.');
    pkg_security.clear_context;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      pkg_security.clear_context;
      RAISE;
  END run_forecast;
END pkg_prediction;
/
SHOW ERRORS PACKAGE pkg_prediction
SHOW ERRORS PACKAGE BODY pkg_prediction

 -- CREATION OF FORECASTS ALERTS
 CREATE OR REPLACE PROCEDURE pr_forecast_alerts (
    p_user_id IN NUMBER
)
AS
    v_count NUMBER := 0;
BEGIN
    pkg_security.check_access(p_user_id, 'RUN_FORECAST');

    FOR rec IN (
        WITH best_methods AS (
            SELECT airport_code, method,
                   ROW_NUMBER() OVER (
                       PARTITION BY airport_code
                       ORDER BY mae, method
                   ) AS rn
            FROM prediction_eval
        ),
        historical_avg AS (
            SELECT airport_code,
                   AVG(claim_count) AS avg_claims
            FROM monthly_claim_stats
            WHERE month_start >= DATE '2015-01-01'
              AND month_start < DATE '2016-01-01'
            GROUP BY airport_code
        )
        SELECT p.airport_code,
               p.target_month,
               p.predicted_count,
               h.avg_claims
        FROM predictions p
        JOIN best_methods b
          ON p.airport_code = b.airport_code
         AND p.method = b.method
        JOIN historical_avg h
          ON p.airport_code = h.airport_code
        WHERE b.rn = 1
          AND p.predicted_count >= h.avg_claims * 1.30
    )
    LOOP
        INSERT INTO alerts (
            alert_type, airport_code, message, severity
        )
        SELECT
            'FORECAST',
            rec.airport_code,
            'High forecast for ' || rec.airport_code ||
            ' in ' || TO_CHAR(rec.target_month, 'YYYY-MM') ||
            ': ' || ROUND(rec.predicted_count, 2) ||
            ' predicted claims.',
            'HIGH'
        FROM dual
        WHERE NOT EXISTS (
            SELECT 1
            FROM alerts
            WHERE alert_type = 'FORECAST'
              AND airport_code = rec.airport_code
              AND message LIKE
                  'High forecast for ' || rec.airport_code ||
                  ' in ' || TO_CHAR(rec.target_month, 'YYYY-MM') || ':%'
        );

        v_count := v_count + SQL%ROWCOUNT;
    END LOOP;

    COMMIT;

    DBMS_OUTPUT.PUT_LINE(
        'Forecast alerts created: ' || v_count
    );

    pkg_security.clear_context;

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        pkg_security.clear_context;
        RAISE;
END;
/
-- =====================================================
-- RUN PREDICTIONS AND FORECAST ALERTS
-- =====================================================

SET SERVEROUTPUT ON;

EXEC pkg_prediction.run_forecast(1);

EXEC pr_forecast_alerts(1);

-- Check prediction evaluations
SELECT airport_code, method, test_months, mae
FROM prediction_eval
ORDER BY airport_code, mae;

-- Check January 2016 predictions
SELECT airport_code, target_month, method, predicted_count
FROM predictions
WHERE target_month = DATE '2016-01-01'
ORDER BY airport_code, method;

-- Check forecast alerts
SELECT alert_id, airport_code, severity, message
FROM alerts
WHERE alert_type = 'FORECAST'
ORDER BY alert_id;
