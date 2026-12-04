
/* ============================================================
   VISITRWANDA INTELLIGENCE
   BUSINESS RULE 5: COMPARABLE SEASONAL PERIODS

   Original business rule:
   Seasonal comparisons must use the same type of data
   and comparable periods.

   Purpose:
   Inspect the available historical data and enforce
   comparable annual gorilla-statistics comparisons.

   Important:
   These inspection queries are READ-ONLY.
   The validation procedure does not modify historical data.
   ============================================================ */


/* ============================================================
   SECTION 1: INSPECT TOURISM METRIC TABLE STRUCTURE
   ============================================================ */

SELECT
    COLUMN_ID,
    COLUMN_NAME,
    DATA_TYPE,
    DATA_LENGTH,
    NULLABLE
FROM USER_TAB_COLUMNS
WHERE TABLE_NAME = 'TOURISM_METRIC'
ORDER BY COLUMN_ID;


/* ============================================================
   SECTION 2: INSPECT AVAILABLE TOURISM INDICATORS
   ============================================================ */

SELECT
    METRIC_ID,
    METRIC_NAME,
    METRIC_DESCRIPTION
FROM TOURISM_METRIC
ORDER BY METRIC_ID;

/*
   Observed indicators:

   METRIC_ID 1:
   New born
   Number of newborn mountain gorillas recorded annually.

   METRIC_ID 2:
   Number of Gorillas Families
   Number of mountain gorilla families recorded annually.

   METRIC_ID 3:
   Total number of monitored gorillas
   Total number of monitored mountain gorillas recorded annually.

   All three indicators are annual measurements.
*/


/* ============================================================
   SECTION 3: INSPECT YEAR DIMENSION STRUCTURE
   ============================================================ */

SELECT
    COLUMN_ID,
    COLUMN_NAME,
    DATA_TYPE,
    NULLABLE
FROM USER_TAB_COLUMNS
WHERE TABLE_NAME = 'YEAR_DIMENSION'
ORDER BY COLUMN_ID;

/*
   Inspection finding:

   YEAR_DIMENSION contains only YEAR_ID.
   YEAR_ID stores the year value directly.
*/


/* ============================================================
   SECTION 4: INSPECT GORILLA STATISTICS STRUCTURE
   ============================================================ */

SELECT
    COLUMN_ID,
    COLUMN_NAME,
    DATA_TYPE,
    NULLABLE
FROM USER_TAB_COLUMNS
WHERE TABLE_NAME = 'GORILLA_STATISTICS'
ORDER BY COLUMN_ID;


/* ============================================================
   SECTION 5: INSPECT ANNUAL GORILLA OBSERVATIONS
   ============================================================ */

SELECT
    G.YEAR_ID,
    G.METRIC_ID,
    M.METRIC_NAME,
    G.VALUE
FROM GORILLA_STATISTICS G
JOIN TOURISM_METRIC M
    ON G.METRIC_ID = M.METRIC_ID
ORDER BY
    G.YEAR_ID,
    G.METRIC_ID;

/*
   Observed historical coverage:

   YEAR 2018: 3 indicators
   YEAR 2019: 3 indicators
   YEAR 2020: 2 indicators
   YEAR 2021: 3 indicators
   YEAR 2022: 2 indicators
   YEAR 2023: 3 indicators
   YEAR 2024: 3 indicators

   Total observations: 19

   Missing observations identified:

   - Metric 1 (New born): missing in 2020.
   - Metric 3 (Total monitored gorillas): missing in 2022.

   Missing observations must not be treated as zero.
*/


/* ============================================================
   SECTION 6: IDENTIFY MISSING INDICATORS BY YEAR
   ============================================================ */

SELECT
    Y.YEAR_ID,
    M.METRIC_ID,
    M.METRIC_NAME
FROM YEAR_DIMENSION Y
CROSS JOIN TOURISM_METRIC M
WHERE Y.YEAR_ID BETWEEN 2018 AND 2024
AND NOT EXISTS (
    SELECT 1
    FROM GORILLA_STATISTICS G
    WHERE G.YEAR_ID = Y.YEAR_ID
      AND G.METRIC_ID = M.METRIC_ID
)
ORDER BY
    Y.YEAR_ID,
    M.METRIC_ID;


/* ============================================================
   SECTION 7: INSPECT ANNUAL COVERAGE BY INDICATOR
   ============================================================ */

SELECT
    G.METRIC_ID,
    M.METRIC_NAME,
    COUNT(*) AS AVAILABLE_OBSERVATIONS,
    MIN(G.YEAR_ID) AS FIRST_YEAR,
    MAX(G.YEAR_ID) AS LAST_YEAR
FROM GORILLA_STATISTICS G
JOIN TOURISM_METRIC M
    ON G.METRIC_ID = M.METRIC_ID
GROUP BY
    G.METRIC_ID,
    M.METRIC_NAME
ORDER BY G.METRIC_ID;


/* ============================================================
   SECTION 8: RULE 5 IMPLEMENTATION

   Procedure:
   PR_VALIDATE_ANNUAL_COMPARISON

   Purpose:
   Validate whether two annual observations can be compared
   for the same gorilla-statistics indicator.

   Validation requirements:

   1. Only annual comparisons are supported.
   2. The tourism indicator must exist.
   3. Both comparison years are required.
   4. The starting year must be earlier than the ending year.
   5. Both years must exist in YEAR_DIMENSION.
   6. The starting year must have an observation.
   7. The ending year must have an observation.
   8. Missing observations must not be treated as zero.

   Scope:
   GORILLA_STATISTICS only.
   ============================================================ */

CREATE OR REPLACE PROCEDURE PR_VALIDATE_ANNUAL_COMPARISON (
    P_METRIC_ID    IN NUMBER,
    P_START_YEAR   IN NUMBER,
    P_END_YEAR     IN NUMBER,
    P_PERIOD_TYPE  IN VARCHAR2
)
AS
    L_COUNT        NUMBER;
    L_START_ROWS   NUMBER;
    L_END_ROWS     NUMBER;
    L_START_VALUES NUMBER;
    L_END_VALUES   NUMBER;

BEGIN

    -- 1. Only annual comparisons are supported.

    IF P_PERIOD_TYPE IS NULL
       OR UPPER(TRIM(P_PERIOD_TYPE)) <> 'ANNUAL' THEN

        RAISE_APPLICATION_ERROR(
            -20021,
            'Unsupported period. Only annual comparisons are available.'
        );

    END IF;


    -- 2. The tourism indicator is required.

    IF P_METRIC_ID IS NULL THEN

        RAISE_APPLICATION_ERROR(
            -20022,
            'A tourism indicator is required.'
        );

    END IF;


    -- 3. Check that the tourism indicator exists.

    SELECT COUNT(*)
    INTO L_COUNT
    FROM TOURISM_METRIC
    WHERE METRIC_ID = P_METRIC_ID;

    IF L_COUNT = 0 THEN

        RAISE_APPLICATION_ERROR(
            -20023,
            'Invalid tourism indicator.'
        );

    END IF;


    -- 4. Both comparison years are required.

    IF P_START_YEAR IS NULL OR P_END_YEAR IS NULL THEN

        RAISE_APPLICATION_ERROR(
            -20024,
            'Both comparison years are required.'
        );

    END IF;


    -- 5. Starting year must be earlier than ending year.

    IF P_START_YEAR >= P_END_YEAR THEN

        RAISE_APPLICATION_ERROR(
            -20025,
            'The starting year must be earlier than the ending year.'
        );

    END IF;


    -- 6. Both years must exist in YEAR_DIMENSION.

    SELECT COUNT(*)
    INTO L_COUNT
    FROM YEAR_DIMENSION
    WHERE YEAR_ID IN (P_START_YEAR, P_END_YEAR);

    IF L_COUNT <> 2 THEN

        RAISE_APPLICATION_ERROR(
            -20026,
            'One or both comparison years are invalid.'
        );

    END IF;


    -- 7. Check the starting year's observation.

    SELECT
        COUNT(*),
        COUNT(VALUE)
    INTO
        L_START_ROWS,
        L_START_VALUES
    FROM GORILLA_STATISTICS
    WHERE METRIC_ID = P_METRIC_ID
      AND YEAR_ID = P_START_YEAR;

    IF L_START_ROWS = 0 OR L_START_VALUES = 0 THEN

        RAISE_APPLICATION_ERROR(
            -20027,
            'No observation exists for the selected indicator in the starting year.'
        );

    END IF;


    -- 8. Check the ending year's observation.

    SELECT
        COUNT(*),
        COUNT(VALUE)
    INTO
        L_END_ROWS,
        L_END_VALUES
    FROM GORILLA_STATISTICS
    WHERE METRIC_ID = P_METRIC_ID
      AND YEAR_ID = P_END_YEAR;

    IF L_END_ROWS = 0 OR L_END_VALUES = 0 THEN

        RAISE_APPLICATION_ERROR(
            -20028,
            'No observation exists for the selected indicator in the ending year.'
        );

    END IF;


    -- 9. Both observations are available.

    DBMS_OUTPUT.PUT_LINE(
        'VALIDATION PASSED: Comparable annual observations are available.'
    );

    DBMS_OUTPUT.PUT_LINE('Indicator ID: ' || P_METRIC_ID);
    DBMS_OUTPUT.PUT_LINE('Starting year: ' || P_START_YEAR);
    DBMS_OUTPUT.PUT_LINE('Ending year: ' || P_END_YEAR);

END;
/

/* ============================================================
   SECTION 9: VERIFY PROCEDURE COMPILATION
   ============================================================ */

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'PR_VALIDATE_ANNUAL_COMPARISON'
  AND OBJECT_TYPE = 'PROCEDURE';

/*
   Actual result:

   PR_VALIDATE_ANNUAL_COMPARISON
   STATUS: VALID
*/


/* ============================================================
   SECTION 10: RULE 5 TEST SCENARIOS AND RESULTS
   ============================================================ */

/*
   TEST 1: VALID ANNUAL COMPARISON

   Indicator: 1 (New born)
   Starting year: 2018
   Ending year: 2019
   Period: ANNUAL

   Expected:
   Accept the comparison.

   Actual:
   PASSED.

   Output:
   VALIDATION PASSED: Comparable annual observations are available.
   Indicator ID: 1
   Starting year: 2018
   Ending year: 2019
*/


/*
   TEST 2: MISSING HISTORICAL OBSERVATION

   Indicator: 1 (New born)
   Starting year: 2019
   Ending year: 2020
   Period: ANNUAL

   Expected:
   Reject the comparison because Metric 1 has no observation in 2020.

   Actual:
   PASSED.

   Error:
   ORA-20028:
   No observation exists for the selected indicator in the ending year.
*/


/*
   TEST 3: UNSUPPORTED MONTHLY COMPARISON

   Indicator: 1 (New born)
   Starting year: 2018
   Ending year: 2019
   Period: MONTHLY

   Expected:
   Reject the comparison because monthly observations are unavailable.

   Actual:
   PASSED.

   Error:
   ORA-20021:
   Unsupported period. Only annual comparisons are available.
*/


/*
   TEST 4: INVALID TOURISM INDICATOR

   Indicator: 99
   Starting year: 2018
   Ending year: 2019
   Period: ANNUAL

   Expected:
   Reject the comparison because indicator 99 does not exist.

   Actual:
   PASSED.

   Error:
   ORA-20023:
   Invalid tourism indicator.
*/


/* ============================================================
   SECTION 11: RULE 5 IMPLEMENTATION CONCLUSION
   ============================================================ */

/*
   ORIGINAL BUSINESS RULE:

   Seasonal comparisons must use the same type of data
   and comparable periods.

   IMPLEMENTATION:

   Procedure:
   PR_VALIDATE_ANNUAL_COMPARISON

   CURRENT SCOPE:

   - Validates annual comparisons in GORILLA_STATISTICS.
   - Requires the same indicator for both years.
   - Requires both years to exist in YEAR_DIMENSION.
   - Rejects missing historical observations.
   - Rejects unsupported monthly and quarterly comparisons.
   - Rejects invalid tourism indicator IDs.
   - Does not modify historical records.

   TEST RESULTS:

   1. Valid annual comparison: PASSED.
   2. Missing observation: PASSED.
   3. Unsupported monthly comparison: PASSED.
   4. Invalid indicator: PASSED.

   LIMITATIONS:

   - Current implementation covers GORILLA_STATISTICS only.
   - Other tourism datasets are not yet covered.
   - Monthly and quarterly comparisons require more detailed
     historical data.
   - The procedure must be called by future analytics
     processes to enforce the validation.
   - The procedure checks that observations exist and are
     non-NULL; it does not independently verify their
     validation status or data source.

   FINAL STATUS:

   PARTIALLY IMPLEMENTED AND TESTED.

   ============================================================ */
