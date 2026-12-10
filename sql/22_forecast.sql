-- A. Make the stock meaningful: simulated stock of medicines that have a current shortage
INSERT INTO inventory (pharmacy_id, medicine_id, batch_no, quantity_on_hand,
                       min_level, expiry_date, stock_status, is_simulated)
SELECT p.pharmacy_id, m.medicine_id, 'B4', TRUNC(DBMS_RANDOM.VALUE(0, 80)), 15,
       TRUNC(SYSDATE) + TRUNC(DBMS_RANDOM.VALUE(60, 500)), 'AVAILABLE', 'Y'
FROM pharmacies p
CROSS JOIN (
    SELECT medicine_id
    FROM (SELECT DISTINCT medicine_id FROM shortage_records
          WHERE medicine_id IS NOT NULL AND status_normalized = 'current'
          ORDER BY DBMS_RANDOM.VALUE)
    FETCH FIRST 30 ROWS ONLY
) m;
COMMIT;

-- B. Monthly series: 12 full months, zeros included
CREATE OR REPLACE VIEW v_monthly_postings AS
SELECT c.month_start, COUNT(DISTINCT s.generic_name) AS drugs_posted
FROM (SELECT ADD_MONTHS(DATE '2025-07-01', LEVEL - 1) AS month_start
        FROM dual CONNECT BY LEVEL <= 12) c
LEFT JOIN shortage_records s
       ON s.initial_posting_date >= c.month_start
      AND s.initial_posting_date <  ADD_MONTHS(c.month_start, 1)
GROUP BY c.month_start;

-- C. Backtest: train on months 1-9, predict months 10-12
CREATE OR REPLACE VIEW v_forecast_backtest AS
WITH m AS (
    SELECT month_start, drugs_posted,
           ROW_NUMBER() OVER (ORDER BY month_start) AS t
    FROM v_monthly_postings
),
fit AS (
    SELECT REGR_SLOPE(drugs_posted, t)     AS slope,
           REGR_INTERCEPT(drugs_posted, t) AS intercept
    FROM m WHERE t <= 9
),
ma AS (
    SELECT AVG(drugs_posted) AS ma3 FROM m WHERE t BETWEEN 7 AND 9
)
SELECT TO_CHAR(m.month_start, 'YYYY-MM')            AS month,
       m.drugs_posted                               AS actual,
       ROUND(fit.intercept + fit.slope * m.t, 1)    AS regression_pred,
       ROUND(ma.ma3, 1)                             AS moving_avg_pred,
       ABS(m.drugs_posted - (fit.intercept + fit.slope * m.t)) AS err_regression,
       ABS(m.drugs_posted - ma.ma3)                 AS err_moving_avg
FROM m CROSS JOIN fit CROSS JOIN ma
WHERE m.t > 9;

-- D. Forecast table
CREATE TABLE shortage_forecast (
    forecast_id         NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_forecast PRIMARY KEY,
    method              VARCHAR2(20) NOT NULL,
    forecast_month      DATE         NOT NULL,
    predicted_postings  NUMBER(6,1)  NOT NULL,
    mae_backtest        NUMBER(6,2)  NOT NULL,
    created_at          TIMESTAMP    DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT ck_forecast_method CHECK (method IN ('MOVING_AVG','REGRESSION')),
    CONSTRAINT uq_forecast UNIQUE (method, forecast_month)
);

-- E. Procedure: refresh the forecast
CREATE OR REPLACE PROCEDURE refresh_forecast IS
    v_slope  NUMBER;
    v_int    NUMBER;
    v_ma     NUMBER;
    v_mae_r  NUMBER;
    v_mae_m  NUMBER;
BEGIN
    SELECT REGR_SLOPE(drugs_posted, t), REGR_INTERCEPT(drugs_posted, t)
      INTO v_slope, v_int
      FROM (SELECT drugs_posted, ROW_NUMBER() OVER (ORDER BY month_start) AS t
              FROM v_monthly_postings);

    IF v_slope IS NULL THEN
        RAISE_APPLICATION_ERROR(-20201, 'Not enough monthly data to fit a forecast.');
    END IF;

    SELECT AVG(drugs_posted) INTO v_ma
      FROM (SELECT drugs_posted, ROW_NUMBER() OVER (ORDER BY month_start DESC) AS rn
              FROM v_monthly_postings)
     WHERE rn <= 3;

    SELECT AVG(err_regression), AVG(err_moving_avg) INTO v_mae_r, v_mae_m
      FROM v_forecast_backtest;

    DELETE FROM shortage_forecast;
    FOR k IN 1 .. 3 LOOP
        INSERT INTO shortage_forecast (method, forecast_month, predicted_postings, mae_backtest)
        VALUES ('REGRESSION', ADD_MONTHS(DATE '2026-07-01', k - 1),
                GREATEST(0, ROUND(v_int + v_slope * (12 + k), 1)), ROUND(v_mae_r, 2));
        INSERT INTO shortage_forecast (method, forecast_month, predicted_postings, mae_backtest)
        VALUES ('MOVING_AVG', ADD_MONTHS(DATE '2026-07-01', k - 1),
                ROUND(v_ma, 1), ROUND(v_mae_m, 2));
    END LOOP;
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('Backtest MAE  regression: ' || ROUND(v_mae_r, 2)
                         || '  moving average: ' || ROUND(v_mae_m, 2));
END refresh_forecast;
/

-- F. Views that use the prediction
CREATE OR REPLACE VIEW v_shortage_outlook AS
SELECT TO_CHAR(f.forecast_month, 'YYYY-MM') AS forecast_month,
       f.method,
       f.predicted_postings,
       ROUND((SELECT AVG(drugs_posted) FROM v_monthly_postings), 1) AS avg_last_12_months,
       CASE WHEN f.predicted_postings > 1.25 * (SELECT AVG(drugs_posted) FROM v_monthly_postings) THEN 'HIGH'
            WHEN f.predicted_postings < 0.75 * (SELECT AVG(drugs_posted) FROM v_monthly_postings) THEN 'LOW'
            ELSE 'NORMAL' END AS outlook
FROM shortage_forecast f
WHERE f.mae_backtest = (SELECT MIN(mae_backtest) FROM shortage_forecast);

CREATE OR REPLACE VIEW v_stock_shortage_warnings AS
SELECT p.pharmacy_name, m.brand_name, m.dispensing_type,
       i.quantity_on_hand, i.min_level,
       s.shortage_reason_category, s.status_normalized AS shortage_status,
       CASE WHEN i.quantity_on_hand <= i.min_level THEN 'REORDER NOW - supply is short'
            ELSE 'WATCH - supply is short' END AS warning,
       i.is_simulated
FROM inventory i
JOIN medicines m  ON m.medicine_id  = i.medicine_id
JOIN pharmacies p ON p.pharmacy_id  = i.pharmacy_id
JOIN (SELECT DISTINCT medicine_id, shortage_reason_category, status_normalized
        FROM shortage_records
       WHERE medicine_id IS NOT NULL AND status_normalized = 'current') s
  ON s.medicine_id = i.medicine_id;

SET SERVEROUTPUT ON
EXEC refresh_forecast;

SELECT * FROM v_forecast_backtest;
SELECT ROUND(AVG(err_regression), 2) AS mae_regression,
       ROUND(AVG(err_moving_avg), 2) AS mae_moving_avg FROM v_forecast_backtest;
SELECT * FROM shortage_forecast ORDER BY method, forecast_month;
SELECT * FROM v_shortage_outlook ORDER BY forecast_month;
SELECT warning, COUNT(*) AS how_many FROM v_stock_shortage_warnings GROUP BY warning;