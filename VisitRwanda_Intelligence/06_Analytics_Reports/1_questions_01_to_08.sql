
-- ============================================================
-- VISITRWANDA INTELLIGENCE
-- PHASE 06: ANALYTICS AND REPORTS
-- QUESTIONS 01 TO 08
-- ============================================================

-- QUESTION 01:
-- How many tourists visited Rwanda during a selected period?

-- QUESTION 02:
-- Which visitor groups contribute most?

-- QUESTION 03:
-- Which years have the highest and lowest visitor numbers?

-- QUESTION 04:
-- How have visitor numbers changed compared with previous periods?

-- QUESTION 05:
-- How much revenue does tourism generate?

-- QUESTION 06:
-- How much do visitors spend?

-- QUESTION 07:
-- What is the predicted visitor demand?

-- QUESTION 08:
-- Which tourism periods may require better business preparation?


-- ============================================================
-- DATA LIMITATIONS
-- ============================================================
-- Q2: Visitor categories are used because country-level
--     visitor data is unavailable in the loaded tables.
--
-- Q3: Annual analysis is used because quarterly data
--     is unavailable.
--
-- Q5 and Q6: Supplementary NISR figures are included
--     directly in SQL, not stored in Oracle tables.
--
-- Q7: Annual prediction is used instead of quarterly
--     prediction because quarterly historical data is unavailable.
--
-- Q8: Annual visitor changes are used to identify years
--     that may require better business preparation.
-- ============================================================


-- ============================================================
-- QUESTION 01
-- HOW MANY TOURISTS VISITED RWANDA DURING A SELECTED PERIOD?
-- SOURCE: VISITOR_STATISTICS
-- AVAILABLE PERIOD: 2008-2024
-- ============================================================

DEFINE start_year = 2008
DEFINE end_year = 2024

SET VERIFY OFF

-- QUERY 1: Annual visitor numbers

SELECT
    YEAR_ID AS VISIT_YEAR,
    RWANDAN_RESIDENTS_NUMBER,
    FOREIGN_RESIDENTS_NUMBER,
    FOREIGN_VISITS_NUMBER,
    TOTAL_VISITORS
FROM VISITOR_STATISTICS
WHERE YEAR_ID BETWEEN &start_year AND &end_year
ORDER BY YEAR_ID;


-- QUERY 2: Summary of visitor numbers

SELECT
    MIN(YEAR_ID) AS FIRST_YEAR,
    MAX(YEAR_ID) AS LAST_YEAR,
    COUNT(*) AS YEARS_RECORDED,
    SUM(TOTAL_VISITORS) AS SUM_OF_ANNUAL_VISITOR_COUNTS,
    ROUND(AVG(TOTAL_VISITORS), 2) AS AVERAGE_ANNUAL_VISITORS,
    MAX(TOTAL_VISITORS) AS HIGHEST_ANNUAL_VISITORS,
    MIN(TOTAL_VISITORS) AS LOWEST_ANNUAL_VISITORS
FROM VISITOR_STATISTICS
WHERE YEAR_ID BETWEEN &start_year AND &end_year;

UNDEFINE start_year
UNDEFINE end_year

SET VERIFY ON;


-- ============================================================
-- QUESTION 02
-- WHICH VISITOR GROUPS CONTRIBUTE MOST?
-- SOURCE: VISITOR_STATISTICS
-- ============================================================

SELECT
    VISITOR_GROUP,
    VISITOR_COUNT,
    VISITOR_PERCENTAGE
FROM (
    SELECT
        'Foreign Visits' AS VISITOR_GROUP,
        SUM(FOREIGN_VISITS_NUMBER) AS VISITOR_COUNT,
        ROUND(
            SUM(FOREIGN_VISITS_NUMBER) /
            NULLIF(SUM(TOTAL_VISITORS), 0) * 100,
            2
        ) AS VISITOR_PERCENTAGE
    FROM VISITOR_STATISTICS

    UNION ALL

    SELECT
        'Rwandan Residents',
        SUM(RWANDAN_RESIDENTS_NUMBER),
        ROUND(
            SUM(RWANDAN_RESIDENTS_NUMBER) /
            NULLIF(SUM(TOTAL_VISITORS), 0) * 100,
            2
        )
    FROM VISITOR_STATISTICS

    UNION ALL

    SELECT
        'Foreign Residents',
        SUM(FOREIGN_RESIDENTS_NUMBER),
        ROUND(
            SUM(FOREIGN_RESIDENTS_NUMBER) /
            NULLIF(SUM(TOTAL_VISITORS), 0) * 100,
            2
        )
    FROM VISITOR_STATISTICS
)
ORDER BY VISITOR_COUNT DESC;


-- ============================================================
-- QUESTION 03
-- WHICH YEARS HAVE THE HIGHEST AND LOWEST VISITOR NUMBERS?
-- SOURCE: PARK_VISITS
-- ANNUAL ANALYSIS
-- ============================================================

-- QUERY 1: Highest and lowest visitor years

SELECT
    'Highest visitor year' AS RESULT_TYPE,
    VISIT_YEAR,
    TOTAL_VISITORS
FROM PARK_VISITS
WHERE TOTAL_VISITORS = (
    SELECT MAX(TOTAL_VISITORS)
    FROM PARK_VISITS
)

UNION ALL

SELECT
    'Lowest visitor year',
    VISIT_YEAR,
    TOTAL_VISITORS
FROM PARK_VISITS
WHERE TOTAL_VISITORS = (
    SELECT MIN(TOTAL_VISITORS)
    FROM PARK_VISITS
);


-- QUERY 2: Rank years by visitor numbers

SELECT
    VISIT_YEAR,
    TOTAL_VISITORS,
    RANK() OVER (
        ORDER BY TOTAL_VISITORS DESC
    ) AS VISITOR_RANK
FROM PARK_VISITS
ORDER BY TOTAL_VISITORS DESC;


-- ============================================================
-- QUESTION 04
-- HOW HAVE VISITOR NUMBERS CHANGED COMPARED WITH
-- PREVIOUS PERIODS?
-- SOURCE: VISITOR_STATISTICS
-- ============================================================

-- QUERY 1: Annual visitor changes

SELECT
    YEAR_ID,
    TOTAL_VISITORS,

    LAG(TOTAL_VISITORS) OVER (
        ORDER BY YEAR_ID
    ) AS PREVIOUS_YEAR_VISITORS,

    TOTAL_VISITORS -
    LAG(TOTAL_VISITORS) OVER (
        ORDER BY YEAR_ID
    ) AS VISITOR_CHANGE,

    ROUND(
        (
            TOTAL_VISITORS -
            LAG(TOTAL_VISITORS) OVER (
                ORDER BY YEAR_ID
            )
        ) /
        NULLIF(
            LAG(TOTAL_VISITORS) OVER (
                ORDER BY YEAR_ID
            ),
            0
        ) * 100,
        2
    ) AS CHANGE_PERCENTAGE

FROM VISITOR_STATISTICS
ORDER BY YEAR_ID;


-- QUERY 2: Overall change between first and last years

SELECT
    MIN(YEAR_ID) AS FIRST_YEAR,
    MAX(YEAR_ID) AS LAST_YEAR,

    MIN(TOTAL_VISITORS) KEEP (
        DENSE_RANK FIRST ORDER BY YEAR_ID
    ) AS FIRST_YEAR_VISITORS,

    MAX(TOTAL_VISITORS) KEEP (
        DENSE_RANK LAST ORDER BY YEAR_ID
    ) AS LAST_YEAR_VISITORS,

    MAX(TOTAL_VISITORS) KEEP (
        DENSE_RANK LAST ORDER BY YEAR_ID
    ) -
    MIN(TOTAL_VISITORS) KEEP (
        DENSE_RANK FIRST ORDER BY YEAR_ID
    ) AS TOTAL_CHANGE,

    ROUND(
        (
            MAX(TOTAL_VISITORS) KEEP (
                DENSE_RANK LAST ORDER BY YEAR_ID
            ) -
            MIN(TOTAL_VISITORS) KEEP (
                DENSE_RANK FIRST ORDER BY YEAR_ID
            )
        ) /
        NULLIF(
            MIN(TOTAL_VISITORS) KEEP (
                DENSE_RANK FIRST ORDER BY YEAR_ID
            ),
            0
        ) * 100,
        2
    ) AS OVERALL_CHANGE_PERCENTAGE

FROM VISITOR_STATISTICS;


-- ============================================================
-- QUESTION 05
-- HOW MUCH REVENUE DOES TOURISM GENERATE?
-- SOURCE: SUPPLEMENTARY NISR FIGURES
-- UNIT: MILLION USD
-- ============================================================

WITH TOURISM_REVENUE AS (
    SELECT 2023 AS REVENUE_YEAR, 563.9 AS REVENUE_USD
    FROM DUAL

    UNION ALL

    SELECT 2024, 579.5
    FROM DUAL

    UNION ALL

    SELECT 2025, 604.5
    FROM DUAL
)

SELECT
    REVENUE_YEAR,
    REVENUE_USD,

    LAG(REVENUE_USD) OVER (
        ORDER BY REVENUE_YEAR
    ) AS PREVIOUS_YEAR_REVENUE,

    ROUND(
        REVENUE_USD -
        LAG(REVENUE_USD) OVER (
            ORDER BY REVENUE_YEAR
        ),
        2
    ) AS REVENUE_CHANGE,

    ROUND(
        (
            REVENUE_USD -
            LAG(REVENUE_USD) OVER (
                ORDER BY REVENUE_YEAR
            )
        ) /
        NULLIF(
            LAG(REVENUE_USD) OVER (
                ORDER BY REVENUE_YEAR
            ),
            0
        ) * 100,
        2
    ) AS GROWTH_PERCENTAGE

FROM TOURISM_REVENUE
ORDER BY REVENUE_YEAR;


-- ============================================================
-- QUESTION 06
-- HOW MUCH DO VISITORS SPEND?
-- SOURCE: SUPPLEMENTARY NISR EXPENDITURE FIGURES
-- UNIT: USD PER VISITOR PER DAY
-- ============================================================

WITH EXPENDITURE_DATA AS (

    SELECT 'Air' AS TRAVEL_MODE, 'Asia' AS REGION,
           108 AS BUSINESS, 62 AS EDUCATION,
           CAST(NULL AS NUMBER) AS HEALTH,
           134 AS HOLIDAY, 60 AS TRANSIT, 98 AS VFR
    FROM DUAL

    UNION ALL
    SELECT 'Air', 'EAC', 102, 34, 47, 115, 63, 56
    FROM DUAL

    UNION ALL
    SELECT 'Air', 'Europe', 117, 74, NULL, 123, 54, 66
    FROM DUAL

    UNION ALL
    SELECT 'Air', 'North America', 110, 30, 138, 138, 68, 79
    FROM DUAL

    UNION ALL
    SELECT 'Air', 'Rest of Africa', 121, 39, 73, 147, 59, 77
    FROM DUAL

    UNION ALL
    SELECT 'Air', 'Rest of the world', 99, NULL, NULL, 180, 75, 89
    FROM DUAL

    UNION ALL
    SELECT 'Land', 'Asia', 29, NULL, NULL, 92, 35, 82
    FROM DUAL

    UNION ALL
    SELECT 'Land', 'EAC', 17, 17, 51, 31, 13, 13
    FROM DUAL

    UNION ALL
    SELECT 'Land', 'Europe', 52, 2, NULL, 100, 56, 61
    FROM DUAL

    UNION ALL
    SELECT 'Land', 'North America', 113, NULL, NULL, 94, 54, 76
    FROM DUAL

    UNION ALL
    SELECT 'Land', 'Rest of Africa', 21, 19, 164, 45, 19, 29
    FROM DUAL

    UNION ALL
    SELECT 'Land', 'Rest of the world', 20, NULL, NULL, 103, 14, 38
    FROM DUAL
),

VISITOR_SPENDING AS (
    SELECT
        TRAVEL_MODE,
        REGION,
        PURPOSE,
        DAILY_EXPENDITURE_USD
    FROM EXPENDITURE_DATA
    UNPIVOT (
        DAILY_EXPENDITURE_USD
        FOR PURPOSE IN (
            BUSINESS AS 'Business',
            EDUCATION AS 'Education',
            HEALTH AS 'Health',
            HOLIDAY AS 'Holiday',
            TRANSIT AS 'Transit',
            VFR AS 'VFR'
        )
    )
)

SELECT
    TRAVEL_MODE,
    REGION,
    PURPOSE,
    DAILY_EXPENDITURE_USD,

    RANK() OVER (
        PARTITION BY TRAVEL_MODE
        ORDER BY DAILY_EXPENDITURE_USD DESC
    ) AS SPENDING_RANK

FROM VISITOR_SPENDING
ORDER BY
    TRAVEL_MODE,
    SPENDING_RANK,
    REGION;


-- ============================================================
-- QUESTION 07
-- WHAT IS THE PREDICTED VISITOR DEMAND?
-- ANNUAL PREDICTION BECAUSE QUARTERLY DATA IS UNAVAILABLE
-- SOURCE: VISITOR_STATISTICS
-- METHOD: LINEAR REGRESSION
-- ============================================================

WITH MODEL_PARAMETERS AS (
    SELECT
        REGR_SLOPE(TOTAL_VISITORS, YEAR_ID) AS SLOPE,
        REGR_INTERCEPT(TOTAL_VISITORS, YEAR_ID) AS INTERCEPT
    FROM VISITOR_STATISTICS
    WHERE TOTAL_VISITORS IS NOT NULL
),

FUTURE_YEARS AS (
    SELECT 2025 AS FORECAST_YEAR FROM DUAL

    UNION ALL

    SELECT 2026 FROM DUAL

    UNION ALL

    SELECT 2027 FROM DUAL
)

SELECT
    F.FORECAST_YEAR,
    ROUND(
        M.INTERCEPT + M.SLOPE * F.FORECAST_YEAR
    ) AS PREDICTED_ANNUAL_VISITORS

FROM FUTURE_YEARS F
CROSS JOIN MODEL_PARAMETERS M
ORDER BY F.FORECAST_YEAR;


-- ============================================================
-- QUESTION 08
-- WHICH TOURISM PERIODS MAY REQUIRE BETTER
-- BUSINESS PREPARATION?
-- SOURCE: VISITOR_STATISTICS
-- ANALYSIS: ANNUAL VISITOR CHANGES
-- ============================================================

WITH ANNUAL_CHANGES AS (
    SELECT
        YEAR_ID,
        TOTAL_VISITORS,

        LAG(TOTAL_VISITORS) OVER (
            ORDER BY YEAR_ID
        ) AS PREVIOUS_YEAR_VISITORS

    FROM VISITOR_STATISTICS
),

CHANGE_ANALYSIS AS (
    SELECT
        YEAR_ID,
        TOTAL_VISITORS,
        PREVIOUS_YEAR_VISITORS,

        ROUND(
            (
                TOTAL_VISITORS - PREVIOUS_YEAR_VISITORS
            ) /
            NULLIF(PREVIOUS_YEAR_VISITORS, 0) * 100,
            2
        ) AS CHANGE_PERCENTAGE

    FROM ANNUAL_CHANGES
)

SELECT
    YEAR_ID,
    TOTAL_VISITORS,
    PREVIOUS_YEAR_VISITORS,
    CHANGE_PERCENTAGE,

    CASE
        WHEN CHANGE_PERCENTAGE <= -10
            THEN 'LOWER DEMAND - REVIEW BUSINESS COSTS'

        WHEN CHANGE_PERCENTAGE >= 10
            THEN 'INCREASING DEMAND - PREPARE RESOURCES'

        ELSE
            'RELATIVELY STABLE - MONITOR DEMAND'
    END AS BUSINESS_PREPARATION_ADVICE

FROM CHANGE_ANALYSIS
ORDER BY YEAR_ID;


-- ============================================================
-- END OF PHASE 06 QUESTIONS 01-08
-- ============================================================
