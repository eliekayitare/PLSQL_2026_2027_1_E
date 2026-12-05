-- PURPOSE
-- Examples for calling and validating EICV7_CLASSIFY_POVERTY.
-- Run 01_create_poverty_classifier.sql first, then run this script while
-- connected as the EICV7 schema owner with EICV7_POVERTY already loaded.

-- EXAMPLE 1: CLASSIFY ONE NEW HOUSEHOLD
-- The function's first argument is p_sol_jan: the household's consumption per
-- adult-equivalent at January 2024 prices. Here it is 500000.
-- The optional second and third arguments are p_poverty_line and p_extreme_line.
-- They are omitted here, so the function uses its defaults: 560127 and 356432.
-- SELECT chooses the expression to return and AS gives that result a readable heading.
SELECT EICV7_CLASSIFY_POVERTY(500000) AS POVERTY_STATUS
-- FROM identifies the row source. DUAL is Oracle's built-in one-row table,
-- useful when testing an expression that does not need a data table.
FROM DUAL;

-- EXAMPLE 2: CLASSIFY HOUSEHOLDS ALREADY IN THE TABLE
-- SELECT lists the columns and calculated result to display.
SELECT HHID,
       SOL_JAN,
       POVERTY_LINE,
       EXTREME_LINE,
       POVERTY AS RECORDED_CODE,
       -- This function call passes the row's consumption and both row-specific thresholds.
       EICV7_CLASSIFY_POVERTY(SOL_JAN, POVERTY_LINE, EXTREME_LINE) AS DERIVED_STATUS
-- FROM identifies the table containing the input household rows.
FROM EICV7_POVERTY
-- FETCH FIRST limits this preview to 20 rows; remove this clause to return every row.
FETCH FIRST 20 ROWS ONLY;

-- EXAMPLE 3: CHECK THE DERIVED RESULTS AGAINST THE STORED CATEGORIES
-- WITH ... AS defines a temporary named result set (a common table expression).
-- CLASSIFIED is the name of this temporary result set; it does not create a table.
WITH CLASSIFIED AS (
    -- SELECT keeps the target code and calculates a category for each row.
    SELECT POVERTY,
           EICV7_CLASSIFY_POVERTY(SOL_JAN, POVERTY_LINE, EXTREME_LINE) AS DERIVED_STATUS
    -- FROM supplies the household records being checked.
    FROM EICV7_POVERTY
)
-- COUNT counts rows. SUM adds values across rows.
SELECT COUNT(*) AS HOUSEHOLDS_CHECKED,
       SUM(
           -- CASE evaluates conditions and returns 1 for a match, otherwise 0.
           -- WHEN introduces a condition; THEN gives its result.
           -- OR means any of the three code/category pairs can count as a match.
           -- AND requires both the stored code and the derived category to match.
           CASE
               WHEN (POVERTY = 1 AND DERIVED_STATUS = 'EXTREME_POOR')
                 OR (POVERTY = 2 AND DERIVED_STATUS = 'POOR')
                 OR (POVERTY = 3 AND DERIVED_STATUS = 'NON_POOR')
               THEN 1
               -- ELSE is the result when none of the WHEN conditions matched.
               ELSE 0
               -- END closes the CASE expression.
           END
       ) AS MATCHING_HOUSEHOLDS,
       SUM(
           CASE
               WHEN (POVERTY = 1 AND DERIVED_STATUS = 'EXTREME_POOR')
                 OR (POVERTY = 2 AND DERIVED_STATUS = 'POOR')
                 OR (POVERTY = 3 AND DERIVED_STATUS = 'NON_POOR')
               THEN 0
               ELSE 1
           END
       ) AS NONMATCHING_HOUSEHOLDS
-- FROM reads the temporary result set created by WITH.
FROM CLASSIFIED;

-- EXAMPLE 4: CALCULATE SURVEY-WEIGHTED HOUSEHOLD SHARES BY PROVINCE
-- This WITH clause creates a temporary set with the province, household weight,
-- and function result needed by the summary below.
WITH CLASSIFIED AS (
    SELECT PROVINCE,
           WEIGHT,
           EICV7_CLASSIFY_POVERTY(SOL_JAN, POVERTY_LINE, EXTREME_LINE) AS POVERTY_STATUS
    FROM EICV7_POVERTY
)
SELECT PROVINCE,
       COUNT(*) AS HOUSEHOLD_RECORDS,
       SUM(WEIGHT) AS SUM_OF_HOUSEHOLD_WEIGHTS,
       -- ROUND limits displayed percentages to two decimal places.
       -- NULLIF returns NULL when the total weight is zero, avoiding division by zero.
       ROUND(
           100 * SUM(CASE WHEN POVERTY_STATUS = 'EXTREME_POOR' THEN WEIGHT ELSE 0 END)
           / NULLIF(SUM(WEIGHT), 0),
           2
       ) AS EXTREME_POOR_WEIGHTED_PCT,
       ROUND(
           100 * SUM(CASE WHEN POVERTY_STATUS = 'POOR' THEN WEIGHT ELSE 0 END)
           / NULLIF(SUM(WEIGHT), 0),
           2
       ) AS POOR_WEIGHTED_PCT,
       ROUND(
           100 * SUM(CASE WHEN POVERTY_STATUS = 'NON_POOR' THEN WEIGHT ELSE 0 END)
           / NULLIF(SUM(WEIGHT), 0),
           2
       ) AS NON_POOR_WEIGHTED_PCT
FROM CLASSIFIED
-- GROUP BY combines rows from the same province into one summary row.
GROUP BY PROVINCE
-- ORDER BY sorts the final province summary in ascending province-code order.
ORDER BY PROVINCE;
