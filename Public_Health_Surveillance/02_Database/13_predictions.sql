-- PHDS DISEASE FORECASTING MODULE
-- Four-week moving average model

SET SERVEROUTPUT ON;

-- ==========================================
-- 1. HISTORICAL FORECAST EVALUATION
-- ==========================================

CREATE OR REPLACE VIEW vw_forecast_evaluation AS
WITH historical_data AS (
    SELECT
        country_id,
        country_code,
        country_name,
        disease_id,
        disease_name,
        report_date,
        cases AS actual_cases,

        AVG(cases) OVER (
            PARTITION BY country_id, disease_id
            ORDER BY report_date
            ROWS BETWEEN 4 PRECEDING AND 1 PRECEDING
        ) AS predicted_cases,

        COUNT(cases) OVER (
            PARTITION BY country_id, disease_id
            ORDER BY report_date
            ROWS BETWEEN 4 PRECEDING AND 1 PRECEDING
        ) AS history_count,

        LAG(report_date, 4) OVER (
            PARTITION BY country_id, disease_id
            ORDER BY report_date
        ) AS earliest_history_date

    FROM vw_disease_surveillance
    WHERE batch_id = 2
      AND period_type = 'WEEKLY'
      AND case_type = 'SUSPECTED'
)
SELECT
    country_id,
    country_code,
    country_name,
    disease_id,
    disease_name,
    report_date,
    actual_cases,
    ROUND(predicted_cases, 2) AS predicted_cases,
    ROUND(
        ABS(actual_cases - predicted_cases), 2
    ) AS absolute_error,
    ROUND(
        POWER(actual_cases - predicted_cases, 2), 2
    ) AS squared_error,
    ROUND(
        100 * ABS(actual_cases - predicted_cases)
        / NULLIF(actual_cases, 0), 2
    ) AS percentage_error
FROM historical_data
WHERE history_count = 4
  AND actual_cases IS NOT NULL
  AND report_date - earliest_history_date = 28;


-- ==========================================
-- 2. MODEL ACCURACY SUMMARY
-- ==========================================

CREATE OR REPLACE VIEW vw_forecast_accuracy AS
SELECT
    country_id,
    country_code,
    country_name,
    disease_id,
    disease_name,
    COUNT(*) AS evaluated_weeks,
    ROUND(AVG(absolute_error), 2) AS mae,
    ROUND(SQRT(AVG(squared_error)), 2) AS rmse,
    ROUND(AVG(percentage_error), 2) AS mape
FROM vw_forecast_evaluation
GROUP BY
    country_id,
    country_code,
    country_name,
    disease_id,
    disease_name;


-- ==========================================
-- 3. PREVENT DUPLICATE FORECASTS
-- Execute constraint creation only once
-- ==========================================

ALTER TABLE disease_forecasts
ADD CONSTRAINT uq_disease_forecast UNIQUE (
    country_id,
    disease_id,
    source_id,
    forecast_date,
    period_type,
    model_name
);


-- ==========================================
-- 4. AUTOMATIC FORECAST GENERATION
-- ==========================================

CREATE OR REPLACE PROCEDURE pr_generate_forecasts
IS
    v_source_id NUMBER;
    v_forecast_count NUMBER;
BEGIN

    SELECT source_id
    INTO v_source_id
    FROM import_batches
    WHERE batch_id = 2;

    MERGE INTO disease_forecasts f
    USING (
        WITH ranked_data AS (
            SELECT
                country_id,
                disease_id,
                report_date,
                cases,
                ROW_NUMBER() OVER (
                    PARTITION BY country_id, disease_id
                    ORDER BY report_date DESC
                ) AS rn
            FROM vw_disease_surveillance
            WHERE batch_id = 2
              AND period_type = 'WEEKLY'
              AND case_type = 'SUSPECTED'
        ),
        latest_data AS (
            SELECT
                country_id,
                disease_id,
                MAX(report_date) AS latest_date,
                ROUND(AVG(cases)) AS predicted_cases
            FROM ranked_data
            WHERE rn <= 4
            GROUP BY country_id, disease_id
            HAVING COUNT(cases) = 4
               AND MAX(report_date)
                   - MIN(report_date) = 21
        ),
        forecast_weeks AS (
            SELECT LEVEL AS week_number
            FROM dual
            CONNECT BY LEVEL <= 4
        )
        SELECT
            l.country_id,
            l.disease_id,
            v_source_id AS source_id,
            l.latest_date + (w.week_number * 7)
                AS forecast_date,
            'WEEKLY' AS period_type,
            l.predicted_cases,
            'MOVING_AVERAGE_4' AS model_name
        FROM latest_data l
        CROSS JOIN forecast_weeks w
    ) p

    ON (
        f.country_id = p.country_id
        AND f.disease_id = p.disease_id
        AND f.source_id = p.source_id
        AND f.forecast_date = p.forecast_date
        AND f.period_type = p.period_type
        AND f.model_name = p.model_name
    )

    WHEN NOT MATCHED THEN
        INSERT (
            country_id,
            disease_id,
            source_id,
            forecast_date,
            period_type,
            predicted_cases,
            model_name,
            generated_at
        )
        VALUES (
            p.country_id,
            p.disease_id,
            p.source_id,
            p.forecast_date,
            p.period_type,
            p.predicted_cases,
            p.model_name,
            SYSTIMESTAMP
        );

    v_forecast_count := SQL%ROWCOUNT;

    DBMS_OUTPUT.PUT_LINE('FORECAST GENERATION');
    DBMS_OUTPUT.PUT_LINE('-----------------------');
    DBMS_OUTPUT.PUT_LINE(
        'New forecasts generated: ' || v_forecast_count
    );

END;
/

SHOW ERRORS PROCEDURE pr_generate_forecasts;


-- ==========================================
-- 5. FORECAST VISUALIZATION VIEW
-- ==========================================

CREATE OR REPLACE VIEW vw_disease_forecasts AS
SELECT
    f.forecast_id,
    c.country_id,
    c.country_code,
    c.country_name,
    c.region_name,
    d.disease_id,
    d.disease_name,
    f.source_id,
    f.forecast_date,
    f.period_type,
    f.predicted_cases,
    f.actual_cases,
    f.model_name,
    f.generated_at,
    CASE
        WHEN f.actual_cases IS NOT NULL
        THEN 'EVALUATED'
        WHEN f.forecast_date < TRUNC(SYSDATE)
        THEN 'AWAITING ACTUAL DATA'
        ELSE 'FORECAST'
    END AS forecast_status,
    CASE
        WHEN f.actual_cases IS NOT NULL
        THEN ABS(f.actual_cases - f.predicted_cases)
        ELSE NULL
    END AS absolute_error
FROM disease_forecasts f
JOIN countries c
    ON f.country_id = c.country_id
JOIN diseases d
    ON f.disease_id = d.disease_id;


-- ==========================================
-- 6. UPDATE FORECASTS WITH ACTUAL CASES
-- ==========================================

CREATE OR REPLACE PROCEDURE pr_update_forecast_actuals
IS
    v_updated NUMBER;
BEGIN

    MERGE INTO disease_forecasts f
    USING (
        SELECT
            s.country_id,
            s.disease_id,
            b.source_id,
            s.report_date,
            s.cases
        FROM surveillance_records s
        JOIN import_batches b
            ON s.batch_id = b.batch_id
        WHERE s.batch_id = 2
          AND s.period_type = 'WEEKLY'
          AND s.case_type = 'SUSPECTED'
          AND s.cases IS NOT NULL
    ) a

    ON (
        f.country_id = a.country_id
        AND f.disease_id = a.disease_id
        AND f.source_id = a.source_id
        AND f.forecast_date = a.report_date
        AND f.period_type = 'WEEKLY'
        AND f.model_name = 'MOVING_AVERAGE_4'
    )

    WHEN MATCHED THEN
        UPDATE SET f.actual_cases = a.cases
        WHERE f.actual_cases IS NULL
           OR f.actual_cases <> a.cases;

    v_updated := SQL%ROWCOUNT;

    DBMS_OUTPUT.PUT_LINE(
        'Forecast actual values updated: ' || v_updated
    );

END;
/

SHOW ERRORS PROCEDURE pr_update_forecast_actuals;

-- ==========================================
-- 7. COMPARE TWO FORECASTING METHODS
-- ==========================================

CREATE OR REPLACE VIEW vw_forecast_model_comparison AS
WITH historical_data AS (
    SELECT
        country_id,
        country_code,
        country_name,
        disease_id,
        disease_name,
        report_date,
        cases AS actual_cases,

        LAG(cases, 1) OVER (
            PARTITION BY country_id, disease_id
            ORDER BY report_date
        ) AS week_1,

        LAG(cases, 2) OVER (
            PARTITION BY country_id, disease_id
            ORDER BY report_date
        ) AS week_2,

        LAG(cases, 3) OVER (
            PARTITION BY country_id, disease_id
            ORDER BY report_date
        ) AS week_3,

        LAG(cases, 4) OVER (
            PARTITION BY country_id, disease_id
            ORDER BY report_date
        ) AS week_4,

        LAG(report_date, 4) OVER (
            PARTITION BY country_id, disease_id
            ORDER BY report_date
        ) AS earliest_date

    FROM vw_disease_surveillance
    WHERE batch_id = 2
      AND period_type = 'WEEKLY'
      AND case_type = 'SUSPECTED'
),
predictions AS (
    SELECT
        country_id,
        country_code,
        country_name,
        disease_id,
        disease_name,
        report_date,
        actual_cases,

        (week_1 + week_2 + week_3 + week_4) / 4
            AS sma_prediction,

        (week_1 * 4 +
         week_2 * 3 +
         week_3 * 2 +
         week_4 * 1) / 10
            AS wma_prediction

    FROM historical_data
    WHERE actual_cases IS NOT NULL
      AND week_1 IS NOT NULL
      AND week_2 IS NOT NULL
      AND week_3 IS NOT NULL
      AND week_4 IS NOT NULL
      AND report_date - earliest_date = 28
)
SELECT
    country_id,
    country_code,
    country_name,
    disease_id,
    disease_name,
    report_date,
    actual_cases,
    'MOVING_AVERAGE_4' AS model_name,
    sma_prediction AS predicted_cases,
    ABS(actual_cases - sma_prediction)
        AS absolute_error,
    POWER(actual_cases - sma_prediction, 2)
        AS squared_error,
    100 * ABS(actual_cases - sma_prediction)
        / NULLIF(actual_cases, 0)
        AS percentage_error
FROM predictions

UNION ALL

SELECT
    country_id,
    country_code,
    country_name,
    disease_id,
    disease_name,
    report_date,
    actual_cases,
    'WEIGHTED_MOVING_AVERAGE_4',
    wma_prediction,
    ABS(actual_cases - wma_prediction),
    POWER(actual_cases - wma_prediction, 2),
    100 * ABS(actual_cases - wma_prediction)
        / NULLIF(actual_cases, 0)
FROM predictions;


-- ==========================================
-- 8. MODEL PERFORMANCE SUMMARY
-- ==========================================

CREATE OR REPLACE VIEW vw_model_performance AS
SELECT
    model_name,
    COUNT(*) AS evaluated_records,
    ROUND(AVG(absolute_error), 2) AS mae,
    ROUND(SQRT(AVG(squared_error)), 2) AS rmse,
    ROUND(AVG(percentage_error), 2) AS mape
FROM vw_forecast_model_comparison
GROUP BY model_name;


-- ==========================================
-- 9. BEST PERFORMING MODEL
-- ==========================================

CREATE OR REPLACE VIEW vw_best_forecast_model AS
SELECT
    model_name,
    evaluated_records,
    mae,
    rmse,
    mape,
    CASE
        WHEN DENSE_RANK() OVER (
            ORDER BY mae, rmse
        ) = 1
        THEN 'BEST MODEL'
        ELSE 'ALTERNATIVE MODEL'
    END AS model_status
FROM vw_model_performance;


-- ==========================================
-- 10. MODEL COMPARISON RESULTS
-- ==========================================

SELECT *
FROM vw_best_forecast_model
ORDER BY mae, rmse;


-- Rwanda malaria forecasting comparison

SELECT
    country_name,
    disease_name,
    model_name,
    COUNT(*) AS evaluated_weeks,
    ROUND(AVG(absolute_error), 2) AS mae,
    ROUND(SQRT(AVG(squared_error)), 2) AS rmse,
    ROUND(AVG(percentage_error), 2) AS mape
FROM vw_forecast_model_comparison
WHERE country_code = 'RW'
  AND disease_name = 'MALARIA'
GROUP BY
    country_name,
    disease_name,
    model_name
ORDER BY mae, rmse;

COMMIT;

-- ==========================================
-- 11. WEIGHTED MOVING AVERAGE FORECASTS
-- ==========================================

SET SERVEROUTPUT ON;

CREATE OR REPLACE PROCEDURE pr_generate_weighted_forecasts
IS
    v_source_id NUMBER;
    v_count NUMBER;
BEGIN
    SELECT source_id
    INTO v_source_id
    FROM import_batches
    WHERE batch_id = 2;

    MERGE INTO disease_forecasts f
    USING (
        WITH ranked_data AS (
            SELECT
                country_id,
                disease_id,
                report_date,
                cases,
                ROW_NUMBER() OVER (
                    PARTITION BY country_id, disease_id
                    ORDER BY report_date DESC
                ) AS rn
            FROM vw_disease_surveillance
            WHERE batch_id = 2
              AND period_type = 'WEEKLY'
              AND case_type = 'SUSPECTED'
        ),
        latest_data AS (
            SELECT
                country_id,
                disease_id,
                MAX(report_date) AS latest_date,
                ROUND(
                    SUM(cases * (5 - rn)) / 10
                ) AS predicted_cases
            FROM ranked_data
            WHERE rn <= 4
            GROUP BY country_id, disease_id
            HAVING COUNT(cases) = 4
               AND MAX(report_date)
                   - MIN(report_date) = 21
        ),
        forecast_weeks AS (
            SELECT LEVEL AS week_number
            FROM dual
            CONNECT BY LEVEL <= 4
        )
        SELECT
            l.country_id,
            l.disease_id,
            v_source_id AS source_id,
            l.latest_date + w.week_number * 7
                AS forecast_date,
            l.predicted_cases,
            'WEEKLY' AS period_type,
            'WEIGHTED_MOVING_AVERAGE_4' AS model_name
        FROM latest_data l
        CROSS JOIN forecast_weeks w
    ) p

    ON (
        f.country_id = p.country_id
        AND f.disease_id = p.disease_id
        AND f.source_id = p.source_id
        AND f.forecast_date = p.forecast_date
        AND f.period_type = p.period_type
        AND f.model_name = p.model_name
    )

    WHEN NOT MATCHED THEN
        INSERT (
            country_id,
            disease_id,
            source_id,
            forecast_date,
            period_type,
            predicted_cases,
            model_name,
            generated_at
        )
        VALUES (
            p.country_id,
            p.disease_id,
            p.source_id,
            p.forecast_date,
            p.period_type,
            p.predicted_cases,
            p.model_name,
            SYSTIMESTAMP
        );

    v_count := SQL%ROWCOUNT;

    DBMS_OUTPUT.PUT_LINE(
        'New weighted forecasts: ' || v_count
    );
END;
/

SHOW ERRORS PROCEDURE pr_generate_weighted_forecasts;


-- ==========================================
-- 12. UPDATE ACTUAL VALUES FOR BOTH MODELS
-- ==========================================

CREATE OR REPLACE PROCEDURE pr_update_forecast_actuals
IS
    v_updated NUMBER;
BEGIN
    MERGE INTO disease_forecasts f
    USING (
        SELECT
            s.country_id,
            s.disease_id,
            b.source_id,
            s.report_date,
            s.cases
        FROM surveillance_records s
        JOIN import_batches b
            ON s.batch_id = b.batch_id
        WHERE s.batch_id = 2
          AND s.period_type = 'WEEKLY'
          AND s.case_type = 'SUSPECTED'
          AND s.cases IS NOT NULL
    ) a

    ON (
        f.country_id = a.country_id
        AND f.disease_id = a.disease_id
        AND f.source_id = a.source_id
        AND f.forecast_date = a.report_date
        AND f.period_type = 'WEEKLY'
        AND f.model_name IN (
            'MOVING_AVERAGE_4',
            'WEIGHTED_MOVING_AVERAGE_4'
        )
    )

    WHEN MATCHED THEN
        UPDATE SET f.actual_cases = a.cases
        WHERE f.actual_cases IS NULL
           OR f.actual_cases <> a.cases;

    v_updated := SQL%ROWCOUNT;

    DBMS_OUTPUT.PUT_LINE(
        'Forecast actual values updated: ' || v_updated
    );
END;
/

SHOW ERRORS PROCEDURE pr_update_forecast_actuals;


-- ==========================================
-- 13. GENERATE AND VERIFY FORECASTS
-- ==========================================

BEGIN
    pr_generate_weighted_forecasts;
    pr_update_forecast_actuals;
END;
/

-- Test duplicate prevention

BEGIN
    pr_generate_weighted_forecasts;
END;
/


-- Verify both forecasting models

SELECT
    model_name,
    COUNT(*) AS total_forecasts
FROM disease_forecasts
GROUP BY model_name;


-- Verify total forecasts

SELECT COUNT(*) AS total_forecasts
FROM disease_forecasts;


-- Rwanda malaria forecasting results

SELECT
    country_name,
    disease_name,
    forecast_date,
    predicted_cases,
    model_name
FROM vw_disease_forecasts
WHERE country_code = 'RW'
  AND disease_name = 'MALARIA'
ORDER BY forecast_date, model_name;

COMMIT;