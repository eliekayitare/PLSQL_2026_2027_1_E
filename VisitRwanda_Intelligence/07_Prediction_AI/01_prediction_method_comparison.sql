
-- ============================================================
-- VISITRWANDA INTELLIGENCE
-- PHASE 07: PREDICTION AND AI
-- File: 01_prediction_method_comparison.sql
--
-- Dataset: VISITOR_STATISTICS
-- Historical period: 2008-2024
--
-- Prediction methods:
-- 1. Three-Year Moving Average
-- 2. Linear Regression
--
-- Main forecast year: 2027
-- ============================================================

SET SERVEROUTPUT ON;
SET PAGESIZE 100;
SET LINESIZE 220;
SET VERIFY OFF;

-- ============================================================
-- SECTION 1: HISTORICAL PREDICTIONS
-- Compare both methods for 2011-2024.
-- ============================================================

WITH PREDICTIONS AS (
    SELECT
        YEAR_ID AS VISIT_YEAR,
        TOTAL_VISITORS AS ACTUAL_VISITORS,

        AVG(TOTAL_VISITORS) OVER (
            ORDER BY YEAR_ID
            ROWS BETWEEN 3 PRECEDING AND 1 PRECEDING
        ) AS MOVING_AVERAGE_PREDICTION,

        REGR_INTERCEPT(
            TOTAL_VISITORS, YEAR_ID
        ) OVER (
            ORDER BY YEAR_ID
            ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING
        )
        +
        REGR_SLOPE(
            TOTAL_VISITORS, YEAR_ID
        ) OVER (
            ORDER BY YEAR_ID
            ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING
        ) * YEAR_ID AS REGRESSION_PREDICTION

    FROM VISITOR_STATISTICS
)
SELECT
    VISIT_YEAR,
    ACTUAL_VISITORS,

    ROUND(MOVING_AVERAGE_PREDICTION, 2)
        AS MOVING_AVERAGE_PREDICTION,

    ROUND(REGRESSION_PREDICTION, 2)
        AS REGRESSION_PREDICTION,

    ROUND(
        ABS(ACTUAL_VISITORS - MOVING_AVERAGE_PREDICTION), 2
    ) AS MOVING_AVERAGE_ERROR,

    ROUND(
        ABS(ACTUAL_VISITORS - REGRESSION_PREDICTION), 2
    ) AS REGRESSION_ERROR

FROM PREDICTIONS
WHERE VISIT_YEAR >= 2011
ORDER BY VISIT_YEAR;


-- ============================================================
-- SECTION 2: COMPARE ACCURACY USING MEAN ABSOLUTE ERROR (MAE)
-- Lower MAE indicates better historical prediction accuracy.
-- ============================================================

WITH PREDICTIONS AS (
    SELECT
        YEAR_ID AS VISIT_YEAR,
        TOTAL_VISITORS AS ACTUAL_VISITORS,

        AVG(TOTAL_VISITORS) OVER (
            ORDER BY YEAR_ID
            ROWS BETWEEN 3 PRECEDING AND 1 PRECEDING
        ) AS MOVING_AVERAGE_PREDICTION,

        REGR_INTERCEPT(TOTAL_VISITORS, YEAR_ID) OVER (
            ORDER BY YEAR_ID
            ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING
        )
        +
        REGR_SLOPE(TOTAL_VISITORS, YEAR_ID) OVER (
            ORDER BY YEAR_ID
            ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING
        ) * YEAR_ID AS REGRESSION_PREDICTION

    FROM VISITOR_STATISTICS
),
ERRORS AS (
    SELECT
        VISIT_YEAR,

        ABS(ACTUAL_VISITORS - MOVING_AVERAGE_PREDICTION)
            AS MOVING_AVERAGE_ERROR,

        ABS(ACTUAL_VISITORS - REGRESSION_PREDICTION)
            AS REGRESSION_ERROR

    FROM PREDICTIONS
    WHERE VISIT_YEAR >= 2011
)
SELECT
    COUNT(*) AS TEST_YEARS,

    ROUND(AVG(MOVING_AVERAGE_ERROR), 2)
        AS MOVING_AVERAGE_MAE,

    ROUND(AVG(REGRESSION_ERROR), 2)
        AS REGRESSION_MAE,

    CASE
        WHEN AVG(MOVING_AVERAGE_ERROR)
             < AVG(REGRESSION_ERROR)
            THEN 'MOVING AVERAGE'

        WHEN AVG(REGRESSION_ERROR)
             < AVG(MOVING_AVERAGE_ERROR)
            THEN 'LINEAR REGRESSION'

        ELSE 'BOTH METHODS EQUAL'
    END AS BETTER_METHOD

FROM ERRORS;


-- ============================================================
-- SECTION 3: FORECAST ANNUAL VISITOR DEMAND
-- Selected method: Linear Regression
-- Historical data: 2008-2024
-- ============================================================

WITH MODEL_PARAMETERS AS (
    SELECT
        REGR_INTERCEPT(
            TOTAL_VISITORS, YEAR_ID
        ) AS INTERCEPT_VALUE,

        REGR_SLOPE(
            TOTAL_VISITORS, YEAR_ID
        ) AS SLOPE_VALUE

    FROM VISITOR_STATISTICS
),
FORECAST_YEARS AS (
    SELECT 2025 AS FORECAST_YEAR FROM DUAL
    UNION ALL
    SELECT 2026 FROM DUAL
    UNION ALL
    SELECT 2027 FROM DUAL
)
SELECT
    F.FORECAST_YEAR,

    ROUND(
        M.INTERCEPT_VALUE +
        M.SLOPE_VALUE * F.FORECAST_YEAR
    ) AS PREDICTED_VISITORS

FROM FORECAST_YEARS F
CROSS JOIN MODEL_PARAMETERS M
ORDER BY F.FORECAST_YEAR;


-- ============================================================
-- SECTION 4: 2027 TOURISM DEMAND WARNING
-- Compare predicted demand with latest actual visitor count.
--
-- Warning categories:
-- 1. Demand increase
-- 2. Demand decline
-- 3. Stable demand
-- ============================================================

WITH MODEL AS (
    SELECT
        REGR_INTERCEPT(
            TOTAL_VISITORS, YEAR_ID
        ) AS INTERCEPT_VALUE,

        REGR_SLOPE(
            TOTAL_VISITORS, YEAR_ID
        ) AS SLOPE_VALUE

    FROM VISITOR_STATISTICS
),
LATEST_ACTUAL AS (
    SELECT
        YEAR_ID AS LATEST_YEAR,
        TOTAL_VISITORS AS LATEST_VISITORS

    FROM (
        SELECT
            YEAR_ID,
            TOTAL_VISITORS,
            ROW_NUMBER() OVER (
                ORDER BY YEAR_ID DESC
            ) AS RN

        FROM VISITOR_STATISTICS
    )

    WHERE RN = 1
),
FORECAST AS (
    SELECT
        2027 AS FORECAST_YEAR,

        ROUND(
            M.INTERCEPT_VALUE +
            M.SLOPE_VALUE * 2027
        ) AS PREDICTED_VISITORS

    FROM MODEL M
)
SELECT
    L.LATEST_YEAR,
    L.LATEST_VISITORS,

    F.FORECAST_YEAR,
    F.PREDICTED_VISITORS,

    F.PREDICTED_VISITORS - L.LATEST_VISITORS
        AS VISITOR_DIFFERENCE,

    ROUND(
        (F.PREDICTED_VISITORS - L.LATEST_VISITORS)
        / NULLIF(L.LATEST_VISITORS, 0) * 100,
        2
    ) AS CHANGE_PERCENTAGE,

    CASE
        WHEN F.PREDICTED_VISITORS > L.LATEST_VISITORS
            THEN 'DEMAND INCREASE WARNING'

        WHEN F.PREDICTED_VISITORS < L.LATEST_VISITORS
            THEN 'DEMAND DECLINE WARNING - REVIEW BUSINESS PLANS'

        ELSE 'DEMAND EXPECTED TO REMAIN STABLE'
    END AS DEMAND_WARNING

FROM LATEST_ACTUAL L
CROSS JOIN FORECAST F;


-- ============================================================
-- END OF PHASE 07 PREDICTION CALCULATIONS
-- ============================================================
