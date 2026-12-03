/* ============================================================
   VISITRWANDA INTELLIGENCE
   BUSINESS RULES - INSPECTION FILE
   ============================================================ */


/* ============================================================
   RULE 1: VISITOR NUMBERS, REVENUE AND EXPENDITURE
   CANNOT BE NEGATIVE
   ============================================================ */

-- Check visitor-related columns for negative values
SELECT
    'VISITOR_STATISTICS' AS TABLE_NAME,
    COUNT(*) AS NEGATIVE_RECORDS
FROM VISITOR_STATISTICS
WHERE RWANDAN_RESIDENTS_NUMBER < 0
   OR FOREIGN_RESIDENTS_NUMBER < 0
   OR FOREIGN_VISITS_NUMBER < 0
   OR TOTAL_VISITORS < 0;

-- Inspect constraints on visitor statistics
SELECT
    CONSTRAINT_NAME,
    CONSTRAINT_TYPE,
    STATUS,
    VALIDATED
FROM USER_CONSTRAINTS
WHERE TABLE_NAME = 'VISITOR_STATISTICS';

-- Check available revenue and expenditure columns
SELECT TABLE_NAME, COLUMN_NAME
FROM USER_TAB_COLUMNS
WHERE UPPER(COLUMN_NAME) LIKE '%REVENUE%'
   OR UPPER(COLUMN_NAME) LIKE '%EXPENDITURE%';


/* RULE 1 FINDINGS:
   - No negative visitor values were found in the inspected data.
   - PARK_VISITS already has non-negative CHECK constraints.
   - VISITOR_STATISTICS has no CHECK constraints on visitor numbers.
   - No revenue or expenditure columns currently exist.
   - PR_VALIDATE_VISITOR_NUMBERS was created and tested.
   - Its validation must be called by controlled data operations.
*/


/* ============================================================
   RULE 2: EVERY IMPORTED RECORD MUST HAVE A VALID
   DATA SOURCE AND TIME PERIOD
   ============================================================ */

-- Inspect source and period columns
SELECT
    TABLE_NAME,
    COLUMN_NAME,
    DATA_TYPE,
    NULLABLE
FROM USER_TAB_COLUMNS
WHERE UPPER(COLUMN_NAME) LIKE '%SOURCE%'
   OR UPPER(COLUMN_NAME) LIKE '%YEAR%'
   OR UPPER(COLUMN_NAME) LIKE '%PERIOD%'
   OR UPPER(COLUMN_NAME) LIKE '%DATE%'
ORDER BY TABLE_NAME, COLUMN_ID;


-- Inspect foreign keys referencing YEAR_DIMENSION
SELECT
    C.TABLE_NAME,
    CC.COLUMN_NAME,
    C.CONSTRAINT_NAME,
    C.STATUS,
    C.VALIDATED
FROM USER_CONSTRAINTS C
JOIN USER_CONS_COLUMNS CC
    ON C.CONSTRAINT_NAME = CC.CONSTRAINT_NAME
WHERE C.CONSTRAINT_TYPE = 'R'
AND C.R_CONSTRAINT_NAME IN (
    SELECT CONSTRAINT_NAME
    FROM USER_CONSTRAINTS
    WHERE TABLE_NAME = 'YEAR_DIMENSION'
      AND CONSTRAINT_TYPE IN ('P', 'U')
)
ORDER BY C.TABLE_NAME;


-- Inspect load history
SELECT
    LOG_ID,
    DATASET_NAME,
    LOAD_DATE,
    TOTAL_RECORDS,
    LOADED_RECORDS,
    REJECTED_RECORDS,
    LOAD_STATUS,
    REMARKS
FROM VR_DATA_LOAD_LOG
ORDER BY LOG_ID;


-- Check park visit years against YEAR_DIMENSION
SELECT
    P.VISIT_YEAR,
    CASE
        WHEN Y.YEAR_ID IS NULL THEN 'INVALID YEAR'
        ELSE 'VALID YEAR'
    END AS YEAR_STATUS
FROM PARK_VISITS P
LEFT JOIN YEAR_DIMENSION Y
    ON P.VISIT_YEAR = Y.YEAR_ID
ORDER BY P.VISIT_YEAR;


/* RULE 2 FINDINGS:
   - All six project datasets came from NISR.
   - The load log records dataset names and load results,
     but not the original source organization.
   - Four destination tables have validated year foreign keys:
     ACCOMMODATION_CAPACITY, GORILLA_STATISTICS,
     TOURISM_INVESTMENT and VISITOR_STATISTICS.
   - PARK_VISITS has no year foreign key, but all 20 years
     from 2005 to 2024 matched YEAR_DIMENSION.
   - Establishment start year is not necessarily its
     observation period.
   - PR_VALIDATE_SOURCE_PERIOD was created and tested.
   - Integration into actual import operations remains necessary.
*/


/* ============================================================
   RULE 3: PREVENT DUPLICATE RECORDS FOR THE SAME
   INDICATOR, SOURCE AND PERIOD
   ============================================================ */

-- Inspect primary and unique constraints
SELECT
    TABLE_NAME,
    CONSTRAINT_NAME,
    CONSTRAINT_TYPE,
    STATUS,
    VALIDATED
FROM USER_CONSTRAINTS
WHERE CONSTRAINT_TYPE IN ('P', 'U')
AND TABLE_NAME IN (
    'VISITOR_STATISTICS',
    'PARK_VISITS',
    'ACCOMMODATION_CAPACITY',
    'GORILLA_STATISTICS',
    'TOURISM_INVESTMENT',
    'ESTABLISHMENT'
)
ORDER BY TABLE_NAME, CONSTRAINT_TYPE, CONSTRAINT_NAME;


-- Inspect columns covered by primary and unique constraints
SELECT
    C.TABLE_NAME,
    C.CONSTRAINT_NAME,
    CC.COLUMN_NAME,
    CC.POSITION
FROM USER_CONSTRAINTS C
JOIN USER_CONS_COLUMNS CC
    ON C.CONSTRAINT_NAME = CC.CONSTRAINT_NAME
WHERE C.CONSTRAINT_TYPE IN ('P', 'U')
AND C.TABLE_NAME IN (
    'VISITOR_STATISTICS',
    'PARK_VISITS',
    'ACCOMMODATION_CAPACITY',
    'GORILLA_STATISTICS',
    'TOURISM_INVESTMENT',
    'ESTABLISHMENT'
)
ORDER BY C.TABLE_NAME, C.CONSTRAINT_NAME, CC.POSITION;


-- Inspect accommodation capacity columns
SELECT
    COLUMN_ID,
    COLUMN_NAME,
    DATA_TYPE,
    NULLABLE
FROM USER_TAB_COLUMNS
WHERE TABLE_NAME = 'ACCOMMODATION_CAPACITY'
ORDER BY COLUMN_ID;


-- Check duplicate accommodation business keys
SELECT
    DISTRICT_CODE,
    YEAR_ID,
    CATEGORY,
    COUNT(*) AS RECORD_COUNT
FROM ACCOMMODATION_CAPACITY
GROUP BY DISTRICT_CODE, YEAR_ID, CATEGORY
HAVING COUNT(*) > 1;


-- Check missing district codes
SELECT
    COUNT(*) AS TOTAL_RECORDS,
    COUNT(DISTRICT_CODE) AS RECORDS_WITH_DISTRICT,
    COUNT(*) - COUNT(DISTRICT_CODE) AS RECORDS_WITHOUT_DISTRICT
FROM ACCOMMODATION_CAPACITY;


/* RULE 3 FINDINGS:
   - PARK_VISITS has unique VISIT_YEAR.
   - GORILLA_STATISTICS has unique YEAR_ID + METRIC_ID.
   - TOURISM_INVESTMENT has unique YEAR_ID.
   - VISITOR_STATISTICS has unique YEAR_ID.
   - ESTABLISHMENT has unique STAGING_ROW_ID.
   - ACCOMMODATION_CAPACITY previously had no business-key
     unique constraint.
   - No duplicate accommodation combinations were found.
   - All 418 accommodation records have district codes.
   - UQ_CAPACITY_DISTRICT_YEAR_CAT was added.
   - Duplicate insertion test passed.

   LIMITATION:
   Source-specific duplicate prevention is not fully represented
   because the destination tables do not store source identifiers.
*/
/* ============================================================
   RULE 4: MISSING DATA MUST REMAIN MISSING
   ============================================================ */

SELECT
    TABLE_NAME,
    COLUMN_NAME,
    DATA_TYPE,
    NULLABLE
FROM USER_TAB_COLUMNS
WHERE TABLE_NAME IN (
    'VISITOR_STATISTICS',
    'PARK_VISITS',
    'ACCOMMODATION_CAPACITY',
    'GORILLA_STATISTICS',
    'TOURISM_INVESTMENT',
    'ESTABLISHMENT'
)
AND DATA_TYPE IN ('NUMBER', 'FLOAT', 'BINARY_FLOAT', 'BINARY_DOUBLE')
AND NULLABLE = 'Y'
ORDER BY TABLE_NAME, COLUMN_ID;
SET SERVEROUTPUT ON;

DECLARE
    L_NULL_COUNT NUMBER;
    L_ZERO_COUNT NUMBER;
    L_SQL        VARCHAR2(1000);
BEGIN
    FOR C IN (
        SELECT TABLE_NAME, COLUMN_NAME
        FROM USER_TAB_COLUMNS
        WHERE TABLE_NAME IN (
            'VISITOR_STATISTICS',
            'PARK_VISITS',
            'ACCOMMODATION_CAPACITY',
            'GORILLA_STATISTICS',
            'TOURISM_INVESTMENT',
            'ESTABLISHMENT'
        )
        AND DATA_TYPE = 'NUMBER'
        AND NULLABLE = 'Y'
        ORDER BY TABLE_NAME, COLUMN_ID
    )
    LOOP
        L_SQL :=
            'SELECT COUNT(CASE WHEN "' || C.COLUMN_NAME ||
            '" IS NULL THEN 1 END), ' ||
            'COUNT(CASE WHEN "' || C.COLUMN_NAME ||
            '" = 0 THEN 1 END) FROM "' || C.TABLE_NAME || '"';

        EXECUTE IMMEDIATE L_SQL
            INTO L_NULL_COUNT, L_ZERO_COUNT;

        IF L_NULL_COUNT > 0 OR L_ZERO_COUNT > 0 THEN
            DBMS_OUTPUT.PUT_LINE(
                C.TABLE_NAME || '.' || C.COLUMN_NAME ||
                ' | NULL: ' || L_NULL_COUNT ||
                ' | ZERO: ' || L_ZERO_COUNT
            );
        END IF;
    END LOOP;
END;
/
-- RULE 4: Inspect cleaning procedures for NULL-to-zero replacements

SELECT
    NAME AS PROCEDURE_NAME,
    LINE,
    TEXT
FROM USER_SOURCE
WHERE TYPE = 'PROCEDURE'
AND NAME IN (
    'PR_LOAD_ESTABLISHMENTS',
    'PR_CLEAN_PARK_VISITS',
    'PR_CLEAN_VISITOR_STATISTICS',
    'PR_CLEAN_ACCOMMODATION_CAPACITY',
    'PR_CLEAN_GORILLA_STATISTICS',
    'PR_CLEAN_TOURISM_INVESTMENT'
)
AND (
    UPPER(TEXT) LIKE '%NVL%'
    OR UPPER(TEXT) LIKE '%COALESCE%'
    OR UPPER(TEXT) LIKE '%DEFAULT%'
)
ORDER BY NAME, LINE;
/*
BUSINESS RULE 4: Missing data must remain missing.

INSPECTION RESULTS:
- ESTABLISHMENT contains NULL values in fields such as DISTRICT_CODE,
  OWNER_SEX_CODE, OWNER_NATIONALITY_CODE and YEAR_STARTED_OPERATION.
- TOURISM_INVESTMENT contains a NULL investment value.
- Existing zero values were also found and were not treated as missing.
- NVL expressions found in cleaning procedures were used to display
  'NULL' in rejection messages, not to replace stored values with zero.
- No automatic NULL-to-zero replacement was identified.

DECISION:
Rule 4 is supported by the current data and procedure inspections.
No additional procedure is required at this stage.

STATUS: IMPLEMENTED / SUPPORTED BY INSPECTION
LIMITATION: Future data-loading procedures must continue preserving NULLs.
*/