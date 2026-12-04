# BUSINESS RULE 6: PREDICTIONS MUST ONLY USE VALIDATED HISTORICAL DATA

-- Project: VisitRwanda Intelligence
-- Schema: VR_INTELLIGENCE
-- Business Rule: 06
-- Status: IMPLEMENTED AND TESTED WITH LIMITATIONS

/*
============================================================
1. ORIGINAL BUSINESS RULE
============================================================

Predictions must only use validated historical data.

BUSINESS REASON:
The system should not use incomplete or unsuccessfully loaded
datasets as the basis for tourism predictions. Using data that
has not completed the cleaning and loading process could produce
unreliable prediction results.

IMPLEMENTATION APPROACH:
Use the existing VR_DATA_LOAD_LOG table to check whether the
latest loading process for a dataset is COMPLETED and whether
at least one record was successfully loaded.

Historical observations remain in the existing destination
tables. This implementation does not create another table.
*/


/*
============================================================
2. DATABASE INSPECTION
============================================================

Purpose:
Inspect the existing database to identify how loading status
and successfully loaded records are recorded.

No historical data is modified by these queries.
*/

-- 2.1 Inspect the data load log structure.

DESC VR_DATA_LOAD_LOG;


-- 2.2 Display the available dataset loading records.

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


-- 2.3 Check the available load statuses.

SELECT
    LOAD_STATUS,
    COUNT(*) AS NUMBER_OF_LOADS
FROM VR_DATA_LOAD_LOG
GROUP BY LOAD_STATUS
ORDER BY LOAD_STATUS;


/*
INSPECTION FINDINGS:

- VR_DATA_LOAD_LOG already records dataset loading information.
- The table contains dataset names, total records, successfully
  loaded records, rejected records and load status.
- Six completed dataset loading records were found.
- All six records had LOAD_STATUS = 'COMPLETED'.
- A total of 62,452 source records were processed.
- A total of 62,428 records were loaded.
- A total of 24 records were rejected.

DECISION:
Use VR_DATA_LOAD_LOG for the prediction readiness check.
*/


/*
============================================================
3. BUSINESS RULE IMPLEMENTATION
============================================================

Procedure:
PR_VALIDATE_PREDICTION_DATASET

Checks:
1. A dataset name must be provided.
2. The dataset must exist in VR_DATA_LOAD_LOG.
3. Its latest loading process must be COMPLETED.
4. At least one record must have been successfully loaded.

Clear application errors are raised when a check fails.
*/

CREATE OR REPLACE PROCEDURE PR_VALIDATE_PREDICTION_DATASET (
    P_DATASET_NAME IN VARCHAR2
)
AS
    L_LOAD_STATUS    VR_DATA_LOAD_LOG.LOAD_STATUS%TYPE;
    L_LOADED_RECORDS NUMBER;
BEGIN
    -- Check that a dataset name was provided.
    IF P_DATASET_NAME IS NULL OR TRIM(P_DATASET_NAME) IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20031,
            'Dataset name is required.'
        );
    END IF;

    -- Get the latest loading process for the requested dataset.
    BEGIN
        SELECT LOAD_STATUS, LOADED_RECORDS
        INTO L_LOAD_STATUS, L_LOADED_RECORDS
        FROM (
            SELECT LOAD_STATUS, LOADED_RECORDS
            FROM VR_DATA_LOAD_LOG
            WHERE UPPER(TRIM(DATASET_NAME)) =
                  UPPER(TRIM(P_DATASET_NAME))
            ORDER BY LOAD_DATE DESC, LOG_ID DESC
        )
        WHERE ROWNUM = 1;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20032,
                'Dataset not found in the data load log.'
            );
    END;

    -- Check that the latest loading process completed.
    IF UPPER(TRIM(L_LOAD_STATUS)) <> 'COMPLETED' THEN
        RAISE_APPLICATION_ERROR(
            -20033,
            'Dataset loading is not completed. Prediction is not allowed.'
        );
    END IF;

    -- Check that at least one record was successfully loaded.
    IF L_LOADED_RECORDS IS NULL OR L_LOADED_RECORDS <= 0 THEN
        RAISE_APPLICATION_ERROR(
            -20034,
            'No successfully loaded historical records are available for prediction.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'VALIDATION PASSED: Dataset is eligible for prediction.'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Dataset: ' || P_DATASET_NAME
    );

    DBMS_OUTPUT.PUT_LINE(
        'Successfully loaded records: ' || L_LOADED_RECORDS
    );
END;
/

-- 3.1 Verify that the procedure compiled successfully.

SELECT
    OBJECT_NAME,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'PR_VALIDATE_PREDICTION_DATASET'
AND OBJECT_TYPE = 'PROCEDURE';


/*
============================================================
4. TESTING THE BUSINESS RULE
============================================================

The following tests were executed in Oracle.

IMPORTANT:
Tests that should raise application errors are expected to
display an ORA-200xx error. These errors indicate that the
validation rule correctly rejected the invalid input.
*/


-- TEST 1: An existing completed dataset must be accepted.

SET SERVEROUTPUT ON;

BEGIN
    PR_VALIDATE_PREDICTION_DATASET(
        P_DATASET_NAME => 'GORILLA_STATISTICS'
    );
END;
/

-- ACTUAL RESULT:
-- VALIDATION PASSED: Dataset is eligible for prediction.
-- Dataset: GORILLA_STATISTICS
-- Successfully loaded records: 19
-- PL/SQL procedure successfully completed.

-- TEST 1: PASSED.


-- TEST 2: An unknown dataset must be rejected.

BEGIN
    PR_VALIDATE_PREDICTION_DATASET(
        P_DATASET_NAME => 'UNKNOWN_DATASET'
    );
END;
/

-- ACTUAL RESULT:
-- ORA-20032: Dataset not found in the data load log.

-- TEST 2: PASSED.


-- TEST 3: A NULL dataset name must be rejected.

BEGIN
    PR_VALIDATE_PREDICTION_DATASET(
        P_DATASET_NAME => NULL
    );
END;
/

-- ACTUAL RESULT:
-- ORA-20031: Dataset name is required.

-- TEST 3: PASSED.


-- TEST 4: A blank dataset name must be rejected.

BEGIN
    PR_VALIDATE_PREDICTION_DATASET(
        P_DATASET_NAME => '   '
    );
END;
/

-- ACTUAL RESULT:
-- ORA-20031: Dataset name is required.

-- TEST 4: PASSED.


/*
============================================================
5. TEST RESULTS SUMMARY
============================================================

TEST 1:
Scenario: Existing completed GORILLA_STATISTICS dataset.
Expected: Dataset accepted.
Actual: Accepted; 19 successfully loaded records reported.
Status: PASSED.

TEST 2:
Scenario: Unknown dataset name.
Expected: Dataset rejected.
Actual: ORA-20032 - Dataset not found in the data load log.
Status: PASSED.

TEST 3:
Scenario: NULL dataset name.
Expected: Dataset rejected.
Actual: ORA-20031 - Dataset name is required.
Status: PASSED.

TEST 4:
Scenario: Blank dataset name.
Expected: Dataset rejected.
Actual: ORA-20031 - Dataset name is required.
Status: PASSED.

OVERALL RESULT:
4 OUT OF 4 TESTS PASSED.
*/


/*
============================================================
6. CONCLUSION AND LIMITATIONS
============================================================

IMPLEMENTATION STATUS:
IMPLEMENTED AND TESTED WITH LIMITATIONS.

The procedure PR_VALIDATE_PREDICTION_DATASET successfully
checks whether a dataset:

- Has a provided name.
- Exists in VR_DATA_LOAD_LOG.
- Has a latest loading status of COMPLETED.
- Has at least one successfully loaded record.

The four executed tests passed.

LIMITATIONS:

1. The procedure checks the latest loading status and loaded
   record count. It does not independently validate every
   historical record.

2. The procedure is a prediction-readiness validation check.
   It does not itself generate tourism predictions.

3. The incomplete-load and zero-loaded-record error paths
   (ORA-20033 and ORA-20034) were not directly tested because
   no suitable existing log records were available. Existing
   historical loading records were not modified just to test
   these conditions.

FINAL CONCLUSION:

The business rule has been implemented using the existing
VR_DATA_LOAD_LOG table without creating additional tables or
changing historical data.

The procedure provides a basic control to prevent datasets
without a completed and successful loading process from being
accepted for prediction.
*/