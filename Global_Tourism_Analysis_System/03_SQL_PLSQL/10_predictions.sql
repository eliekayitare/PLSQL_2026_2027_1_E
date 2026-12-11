DESC prediction_results;

-- Prediction using Moving Average

SELECT ROUND(AVG(arrivals)) AS predicted_arrivals
FROM (
    SELECT o.observation_value AS arrivals
    FROM tourism_observations o
    JOIN countries c ON o.country_id = c.country_id
    JOIN tourism_indicators i
        ON o.indicator_id = i.indicator_id
    WHERE c.country_code = 'RWA'
    AND i.indicator_code = 'ST.INT.ARVL'
    AND o.report_year <= 2019
    ORDER BY o.report_year DESC
    FETCH FIRST 3 ROWS ONLY
);

--This method predicts tourist arrivals using the average of the last three years
-- Prediction using Moving Average

SELECT ROUND(AVG(arrivals)) AS predicted_arrivals
FROM (
    SELECT o.observation_value AS arrivals
    FROM tourism_observations o
    JOIN countries c ON o.country_id = c.country_id
    JOIN tourism_indicators i
        ON o.indicator_id = i.indicator_id
    WHERE c.country_code = 'RWA'
    AND i.indicator_code = 'ST.INT.ARVL'
    AND o.report_year <= 2019
    ORDER BY o.report_year DESC
    FETCH FIRST 3 ROWS ONLY
);

--This method uses historical data to identify a trend and predict future tourist arrivals

-- Prediction using Linear Regression

SELECT ROUND(
    REGR_INTERCEPT(o.observation_value, o.report_year)
    + REGR_SLOPE(o.observation_value, o.report_year) * 2020
) AS predicted_arrivals
FROM tourism_observations o
JOIN countries c ON o.country_id = c.country_id
JOIN tourism_indicators i
    ON o.indicator_id = i.indicator_id
WHERE c.country_code = 'RWA'
AND i.indicator_code = 'ST.INT.ARVL'
AND o.report_year <= 2019;


SELECT column_name, identity_column
FROM user_tab_cols
WHERE table_name = 'PREDICTION_RESULTS'
AND column_name = 'PREDICTION_ID';

SELECT constraint_name, search_condition_vc
FROM user_constraints
WHERE table_name = 'PREDICTION_RESULTS'
AND constraint_type = 'C';

-- Store Moving Average prediction

INSERT INTO prediction_results (
    country_id,
    indicator_id,
    prediction_year,
    predicted_value,
    prediction_method,
    training_end_year,
    created_at
)
SELECT
    o.country_id,
    o.indicator_id,
    2020,
    ROUND(AVG(o.observation_value)),
    'MOVING_AVERAGE',
    2019,
    SYSTIMESTAMP
FROM tourism_observations o
JOIN countries c
    ON o.country_id = c.country_id
JOIN tourism_indicators i
    ON o.indicator_id = i.indicator_id
WHERE c.country_code = 'RWA'
AND i.indicator_code = 'ST.INT.ARVL'
AND o.report_year BETWEEN 2017 AND 2019
GROUP BY o.country_id, o.indicator_id
HAVING COUNT(DISTINCT o.report_year) = 3;

-- Store Linear Regression prediction

INSERT INTO prediction_results (
    country_id,
    indicator_id,
    prediction_year,
    predicted_value,
    prediction_method,
    training_end_year,
    created_at
)
SELECT
    o.country_id,
    o.indicator_id,
    2020,
    ROUND(
        REGR_SLOPE(o.observation_value, o.report_year)
        * 2020 +
        REGR_INTERCEPT(o.observation_value, o.report_year)
    ),
    'LINEAR_REGRESSION',
    2019,
    SYSTIMESTAMP
FROM tourism_observations o
JOIN countries c
    ON o.country_id = c.country_id
JOIN tourism_indicators i
    ON o.indicator_id = i.indicator_id
WHERE c.country_code = 'RWA'
AND i.indicator_code = 'ST.INT.ARVL'
AND o.report_year BETWEEN 2006 AND 2019
GROUP BY o.country_id, o.indicator_id
HAVING COUNT(DISTINCT o.report_year) >= 2;


SELECT
    c.country_name,
    p.prediction_year,
    p.prediction_method,
    p.predicted_value,
    p.training_end_year
FROM prediction_results p
JOIN countries c
    ON p.country_id = c.country_id
ORDER BY p.prediction_id;

COMMIT;

-- Evaluate Moving Average accuracy for 2019

WITH tourism_data AS (
    SELECT o.report_year, o.observation_value
    FROM tourism_observations o
    JOIN countries c
        ON o.country_id = c.country_id
    JOIN tourism_indicators i
        ON o.indicator_id = i.indicator_id
    WHERE c.country_code = 'RWA'
    AND i.indicator_code = 'ST.INT.ARVL'
),
evaluation AS (
    SELECT
        ROUND(AVG(CASE
            WHEN report_year BETWEEN 2016 AND 2018
            THEN observation_value
        END)) AS predicted_value,
        MAX(CASE
            WHEN report_year = 2019
            THEN observation_value
        END) AS actual_value
    FROM tourism_data
)
SELECT
    'MOVING_AVERAGE' AS method,
    predicted_value,
    actual_value,
    ABS(predicted_value - actual_value) AS absolute_error,
    ROUND(
        ABS(predicted_value - actual_value)
        / NULLIF(actual_value, 0) * 100, 2
    ) AS percentage_error
FROM evaluation;

-- Evaluate Linear Regression accuracy for 2019

WITH tourism_data AS (
    SELECT o.report_year, o.observation_value
    FROM tourism_observations o
    JOIN countries c
        ON o.country_id = c.country_id
    JOIN tourism_indicators i
        ON o.indicator_id = i.indicator_id
    WHERE c.country_code = 'RWA'
    AND i.indicator_code = 'ST.INT.ARVL'
),
prediction AS (
    SELECT ROUND(
        REGR_SLOPE(observation_value, report_year)
        * 2019 +
        REGR_INTERCEPT(observation_value, report_year)
    ) AS predicted_value
    FROM tourism_data
    WHERE report_year BETWEEN 2006 AND 2018
),
actual AS (
    SELECT observation_value AS actual_value
    FROM tourism_data
    WHERE report_year = 2019
)
SELECT
    'LINEAR_REGRESSION' AS method,
    p.predicted_value,
    a.actual_value,
    ABS(p.predicted_value - a.actual_value)
        AS absolute_error,
    ROUND(
        ABS(p.predicted_value - a.actual_value)
        / NULLIF(a.actual_value, 0) * 100, 2
    ) AS percentage_error
FROM prediction p
CROSS JOIN actual a;


-- Automatically compare prediction methods

WITH tourism_data AS (
    SELECT o.report_year, o.observation_value
    FROM tourism_observations o
    JOIN countries c
        ON o.country_id = c.country_id
    JOIN tourism_indicators i
        ON o.indicator_id = i.indicator_id
    WHERE c.country_code = 'RWA'
    AND i.indicator_code = 'ST.INT.ARVL'
),
predictions AS (
    SELECT
        'MOVING_AVERAGE' AS method,
        ROUND(AVG(observation_value)) AS predicted_value
    FROM tourism_data
    WHERE report_year BETWEEN 2016 AND 2018

    UNION ALL

    SELECT
        'LINEAR_REGRESSION',
        ROUND(
            REGR_SLOPE(observation_value, report_year)
            * 2019 +
            REGR_INTERCEPT(observation_value, report_year)
        )
    FROM tourism_data
    WHERE report_year BETWEEN 2006 AND 2018
),
evaluation AS (
    SELECT
        p.method,
        p.predicted_value,
        t.observation_value AS actual_value,
        ABS(p.predicted_value - t.observation_value)
            AS absolute_error,
        ROUND(
            ABS(p.predicted_value - t.observation_value)
            / NULLIF(t.observation_value, 0) * 100, 2
        ) AS percentage_error
    FROM predictions p
    CROSS JOIN tourism_data t
    WHERE t.report_year = 2019
)
SELECT
    method,
    predicted_value,
    actual_value,
    absolute_error,
    percentage_error,
    DENSE_RANK() OVER (
        ORDER BY absolute_error
    ) AS method_rank
FROM evaluation
ORDER BY method_rank;


CREATE OR REPLACE FUNCTION fn_predict_tourism (
    p_country_code   IN VARCHAR2,
    p_indicator_code IN VARCHAR2,
    p_prediction_year IN NUMBER,
    p_method         IN VARCHAR2
)
RETURN NUMBER
IS
    v_prediction NUMBER;
    v_count NUMBER;
BEGIN
    IF UPPER(p_method) = 'MOVING_AVERAGE' THEN

        SELECT AVG(o.observation_value),
               COUNT(DISTINCT o.report_year)
        INTO v_prediction, v_count
        FROM tourism_observations o
        JOIN countries c
            ON o.country_id = c.country_id
        JOIN tourism_indicators i
            ON o.indicator_id = i.indicator_id
        WHERE c.country_code = UPPER(p_country_code)
        AND i.indicator_code = UPPER(p_indicator_code)
        AND o.report_year BETWEEN
            p_prediction_year - 3
            AND p_prediction_year - 1;

        IF v_count < 3 THEN
            RAISE_APPLICATION_ERROR(
                -20010, 'Insufficient historical data.'
            );
        END IF;

    ELSIF UPPER(p_method) = 'LINEAR_REGRESSION' THEN

        SELECT
            REGR_SLOPE(o.observation_value, o.report_year)
            * p_prediction_year +
            REGR_INTERCEPT(o.observation_value, o.report_year),
            COUNT(DISTINCT o.report_year)
        INTO v_prediction, v_count
        FROM tourism_observations o
        JOIN countries c
            ON o.country_id = c.country_id
        JOIN tourism_indicators i
            ON o.indicator_id = i.indicator_id
        WHERE c.country_code = UPPER(p_country_code)
        AND i.indicator_code = UPPER(p_indicator_code)
        AND o.report_year < p_prediction_year;

        IF v_count < 2 THEN
            RAISE_APPLICATION_ERROR(
                -20010, 'Insufficient historical data.'
            );
        END IF;

    ELSE
        RAISE_APPLICATION_ERROR(
            -20011, 'Invalid prediction method.'
        );
    END IF;

    RETURN ROUND(GREATEST(v_prediction, 0), 2);
END;
/

SHOW ERRORS FUNCTION fn_predict_tourism;

SELECT fn_predict_tourism(
    'RWA', 'ST.INT.ARVL', 2020, 'MOVING_AVERAGE'
) AS predicted_arrivals
FROM dual;

SELECT fn_predict_tourism(
    'FRA', 'ST.INT.ARVL', 2020, 'LINEAR_REGRESSION'
) AS predicted_arrivals
FROM dual;

SELECT fn_predict_tourism(
    'USA', 'ST.INT.ARVL', 2020, 'MOVING_AVERAGE'
) AS predicted_arrivals
FROM dual;