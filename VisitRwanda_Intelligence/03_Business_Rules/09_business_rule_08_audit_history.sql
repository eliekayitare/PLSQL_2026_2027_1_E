
/*
===============================================================
VISITRWANDA INTELLIGENCE
BUSINESS RULE 8: AUDIT HISTORY
INSPECTION - READ ONLY
===============================================================
*/

-- 1. Inspect audit-related tables.
SELECT
    TABLE_NAME
FROM USER_TABLES
WHERE UPPER(TABLE_NAME) LIKE '%AUDIT%'
   OR UPPER(TABLE_NAME) LIKE '%LOG%'
   OR UPPER(TABLE_NAME) LIKE '%HISTORY%'
ORDER BY TABLE_NAME;


-- 2. Inspect existing database triggers.
SELECT
    TRIGGER_NAME,
    TABLE_NAME,
    TRIGGER_TYPE,
    TRIGGERING_EVENT,
    STATUS
FROM USER_TRIGGERS
ORDER BY TABLE_NAME, TRIGGER_NAME;


-- 3. Inspect audit-related procedures and packages.
SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE UPPER(OBJECT_NAME) LIKE '%AUDIT%'
   OR UPPER(OBJECT_NAME) LIKE '%HISTORY%'
ORDER BY OBJECT_TYPE, OBJECT_NAME;


-- 4. Inspect columns in existing audit-related tables.
SELECT
    TABLE_NAME,
    COLUMN_ID,
    COLUMN_NAME,
    DATA_TYPE,
    NULLABLE
FROM USER_TAB_COLUMNS
WHERE UPPER(TABLE_NAME) LIKE '%AUDIT%'
   OR UPPER(TABLE_NAME) LIKE '%HISTORY%'
ORDER BY TABLE_NAME, COLUMN_ID;


-- 5. Inspect the existing data load log.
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


-- 6. Inspect existing data rejection records.
SELECT
    COUNT(*) AS TOTAL_REJECTION_RECORDS
FROM VR_DATA_REJECTIONS;

/*
===============================================================
BUSINESS RULE 8: AUDIT HISTORY
INSPECTION FINDINGS AND IMPLEMENTATION PLAN
===============================================================

ORIGINAL BUSINESS RULE:
Every important data change must be recorded in audit history.

BUSINESS REASON:
Recording important database changes makes it possible to
identify who changed data, what was changed, and when the
change occurred.

AFFECTED TABLES:
- ESTABLISHMENT
- PARK_VISITS
- VISITOR_STATISTICS
- ACCOMMODATION_CAPACITY
- GORILLA_STATISTICS
- TOURISM_INVESTMENT
- Other important project tables.

INSPECTION FINDINGS:

1. Only VR_DATA_LOAD_LOG was found among audit/log/history
   table names.

2. No database triggers were found.

3. No audit-related procedures or packages were found.

4. No audit or history table columns were found.

5. VR_DATA_LOAD_LOG contains six completed data-load records.

6. VR_DATA_REJECTIONS contains 24 rejected import records.

7. Existing loading and rejection records do not provide
   a complete history of business-table INSERT, UPDATE,
   and DELETE operations.

IMPLEMENTATION PLAN:

1. Create a dedicated audit history table.

2. Record the affected table and operation.

3. Record the database user responsible for the change.

4. Record the date and time of the change.

5. Record the old and new values where applicable.

6. Implement audit triggers for important business tables.

7. Test INSERT, UPDATE, and DELETE auditing.

TEST SCENARIOS:

TEST 1:
Inspect existing audit tables.
Expected: No dedicated audit history table exists.

TEST 2:
Inspect existing triggers.
Expected: No triggers exist.

TEST 3:
Inspect audit-related procedures and packages.
Expected: No matching objects exist.

TEST 4:
Inspect data-loading and rejection records.
Expected: Six completed loads and 24 rejection records.

ACTUAL RESULTS:
All four inspection scenarios completed successfully.

FINAL STATUS:
NEEDS ADDITIONAL STRUCTURES - IMPLEMENTATION PENDING.

IMPLEMENTATION LOCATION:
05_Triggers_Audit

IMPORTANT:
This inspection did not modify historical data,
database objects, or existing load records.

===============================================================
END OF BUSINESS RULE 8
===============================================================
*/
