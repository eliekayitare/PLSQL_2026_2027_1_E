
/*
===============================================================
VISITRWANDA INTELLIGENCE
BUSINESS RULE 6: PREDICTIONS MUST ONLY USE VALIDATED HISTORICAL DATA
===============================================================

ORIGINAL BUSINESS RULE:
Predictions must only use validated historical data.

BUSINESS REASON:
Predictions should be based on reliable, cleaned historical
records. Raw staging records and rejected records must not
influence prediction results.

AFFECTED TABLES:
- PARK_VISITS
- VISITOR_STATISTICS
- ACCOMMODATION_CAPACITY
- GORILLA_STATISTICS
- TOURISM_INVESTMENT
- ESTABLISHMENT
- VR_DATA_LOAD_LOG
- VR_DATA_REJECTIONS

ENFORCEMENT APPROACH:
Future prediction procedures must read from cleaned destination
tables and exclude rejected or unvalidated records.

No prediction procedure is created in this rule because the
prediction module has not yet been implemented.

===============================================================
SECTION 1: INSPECT PREDICTION-RELATED DATABASE OBJECTS
===============================================================
*/

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE UPPER(OBJECT_NAME) LIKE '%PREDICT%'
   OR UPPER(OBJECT_NAME) LIKE '%FORECAST%'
   OR UPPER(OBJECT_NAME) LIKE '%MODEL%'
ORDER BY OBJECT_TYPE, OBJECT_NAME;


/*
===============================================================
SECTION 2: INSPECT VALIDATION-RELATED COLUMNS
===============================================================
*/

SELECT
    TABLE_NAME,
    COLUMN_NAME,
    DATA_TYPE,
    NULLABLE
FROM USER_TAB_COLUMNS
WHERE UPPER(COLUMN_NAME) LIKE '%VALID%'
   OR UPPER(COLUMN_NAME) LIKE '%APPROV%'
   OR UPPER(COLUMN_NAME) LIKE '%STATUS%'
   OR UPPER(COLUMN_NAME) LIKE '%QUALITY%'
ORDER BY TABLE_NAME, COLUMN_ID;


/*
===============================================================
SECTION 3: INSPECT DATA LOAD LOG STRUCTURE
===============================================================
*/

SELECT
    COLUMN_ID,
    COLUMN_NAME,
    DATA_TYPE
FROM USER_TAB_COLUMNS
WHERE TABLE_NAME = 'VR_DATA_LOAD_LOG'
ORDER BY COLUMN_ID;


/*
===============================================================
SECTION 4: VERIFY COMPLETED DATA LOADS
===============================================================
*/

SELECT
    LOG_ID,
    DATASET_NAME,
    TOTAL_RECORDS,
    LOADED_RECORDS,
    REJECTED_RECORDS,
    LOAD_STATUS,
    REMARKS
FROM VR_DATA_LOAD_LOG
ORDER BY LOG_ID;


/*
===============================================================
SECTION 5: SUMMARIZE DATA LOAD RESULTS
===============================================================
*/

SELECT
    SUM(TOTAL_RECORDS) AS TOTAL_SOURCE_RECORDS,
    SUM(LOADED_RECORDS) AS TOTAL_LOADED_RECORDS,
    SUM(REJECTED_RECORDS) AS TOTAL_REJECTED_RECORDS,
    SUM(
        CASE
            WHEN LOAD_STATUS = 'COMPLETED' THEN 1
            ELSE 0
        END
    ) AS COMPLETED_LOADS
FROM VR_DATA_LOAD_LOG;


/*
===============================================================
SECTION 6: VERIFY REJECTED RECORDS ARE TRACKED SEPARATELY
===============================================================
*/

SELECT
    COUNT(*) AS TOTAL_REJECTED_RECORDS
FROM VR_DATA_REJECTIONS;


/*
===============================================================
SECTION 7: BUSINESS RULE IMPLEMENTATION DOCUMENTATION
===============================================================

INSPECTION FINDINGS:

1. No prediction, forecast, or model objects currently exist.

2. No dedicated validation-status column was found in the
   historical destination tables.

3. VR_DATA_LOAD_LOG records completed data-cleaning operations.

4. Six completed data loads contain:
   - Total source records: 62,452
   - Successfully loaded records: 62,428
   - Rejected records: 24

5. Rejected records are tracked separately from loaded records.

IMPLEMENTATION PLAN:

1. Prediction procedures must use cleaned destination tables.

2. Raw staging tables must not be used as prediction inputs.

3. Rejected records must not be included in predictions.

4. Missing historical values must remain missing and must not
   automatically be interpreted as zero.

5. Predictions must use comparable and validated historical
   observations.

TEST SCENARIOS:

TEST 1:
Inspect prediction-related objects.
Expected result: No prediction objects exist yet.

TEST 2:
Inspect validation-related columns.
Expected result: No dedicated historical validation flag exists.

TEST 3:
Inspect completed data loads.
Expected result: Six completed loads are recorded.

TEST 4:
Inspect rejected records.
Expected result: Rejected records are tracked separately.

ACTUAL RESULTS:
All four inspection scenarios were completed successfully.

FINAL STATUS:
PARTIALLY SUPPORTED - PREDICTION ENFORCEMENT PENDING.

REASON:
Cleaned historical data and rejection records are available.
However, prediction procedures and explicit prediction
validation controls have not yet been implemented.

===============================================================
END OF BUSINESS RULE 6
===============================================================
*/
