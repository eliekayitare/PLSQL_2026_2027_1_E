CREATE OR REPLACE PACKAGE BODY HOSPITAL_IMPORT_PKG AS

    PROCEDURE IMPORT_HOSPITAL_DATA IS
        V_IMPORT_ID NUMBER;
        V_TOTAL     NUMBER;
        V_ACCEPTED  NUMBER;
        V_REJECTED  NUMBER;
    BEGIN
        -- Start a new import log
        INSERT INTO HOSPITAL_IMPORT_LOG (
            SOURCE_TABLE,
            IMPORT_STATUS,
            IMPORT_REMARKS
        )
        VALUES (
            'STG_HOSPITAL_OPD',
            'STARTED',
            'Import validation started.'
        )
        RETURNING IMPORT_ID INTO V_IMPORT_ID;

        -- Count source records
        SELECT COUNT(*)
        INTO V_TOTAL
        FROM STG_HOSPITAL_OPD;

        -- Count unique clean records
        SELECT COUNT(*)
        INTO V_ACCEPTED
        FROM CLEAN_HOSPITAL_OPD;

        -- Count recorded rejected records
        SELECT COUNT(*)
        INTO V_REJECTED
        FROM HOSPITAL_DATA_REJECTS;

        -- Finish this controlled validation run
        UPDATE HOSPITAL_IMPORT_LOG
        SET TOTAL_RECORDS = V_TOTAL,
            ACCEPTED_RECORDS = V_ACCEPTED,
            REJECTED_RECORDS = V_REJECTED,
            IMPORT_STATUS = 'COMPLETED',
            IMPORT_FINISHED_AT = SYSTIMESTAMP,
            IMPORT_REMARKS =
                'Existing clean dataset verified. No duplicate insertion performed.'
        WHERE IMPORT_ID = V_IMPORT_ID;

        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Import validation completed.');
        DBMS_OUTPUT.PUT_LINE('Import ID: ' || V_IMPORT_ID);
        DBMS_OUTPUT.PUT_LINE('Staging records: ' || V_TOTAL);
        DBMS_OUTPUT.PUT_LINE('Clean records: ' || V_ACCEPTED);
        DBMS_OUTPUT.PUT_LINE('Recorded exclusions: ' || V_REJECTED);

    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END IMPORT_HOSPITAL_DATA;


    PROCEDURE DISPLAY_IMPORT_REPORT (
        P_IMPORT_ID IN HOSPITAL_IMPORT_LOG.IMPORT_ID%TYPE
    ) IS
        V_LOG HOSPITAL_IMPORT_LOG%ROWTYPE;
    BEGIN
        SELECT *
        INTO V_LOG
        FROM HOSPITAL_IMPORT_LOG
        WHERE IMPORT_ID = P_IMPORT_ID;

        DBMS_OUTPUT.PUT_LINE('========== HOSPITAL IMPORT REPORT ==========');
        DBMS_OUTPUT.PUT_LINE('Import ID: ' || V_LOG.IMPORT_ID);
        DBMS_OUTPUT.PUT_LINE('Source: ' || V_LOG.SOURCE_TABLE);
        DBMS_OUTPUT.PUT_LINE('Total records: ' || V_LOG.TOTAL_RECORDS);
        DBMS_OUTPUT.PUT_LINE('Accepted records: ' || V_LOG.ACCEPTED_RECORDS);
        DBMS_OUTPUT.PUT_LINE('Rejected records: ' || V_LOG.REJECTED_RECORDS);
        DBMS_OUTPUT.PUT_LINE('Status: ' || V_LOG.IMPORT_STATUS);
        DBMS_OUTPUT.PUT_LINE('Started: ' || V_LOG.IMPORT_STARTED_AT);
        DBMS_OUTPUT.PUT_LINE('Finished: ' || V_LOG.IMPORT_FINISHED_AT);
        DBMS_OUTPUT.PUT_LINE('Remarks: ' || V_LOG.IMPORT_REMARKS);
        DBMS_OUTPUT.PUT_LINE('============================================');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE(
                'No import report found for ID ' || P_IMPORT_ID
            );
    END DISPLAY_IMPORT_REPORT;

END HOSPITAL_IMPORT_PKG;
/

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'HOSPITAL_IMPORT_PKG'
ORDER BY OBJECT_TYPE;

SELECT
    NAME,
    TYPE,
    LINE,
    POSITION,
    TEXT
FROM USER_ERRORS
WHERE NAME = 'HOSPITAL_IMPORT_PKG'
ORDER BY SEQUENCE;

--test_hospital_import
SET SERVEROUTPUT ON;

BEGIN
    HOSPITAL_IMPORT_PKG.IMPORT_HOSPITAL_DATA;
END;
/
--display_import_report
SET SERVEROUTPUT ON;

BEGIN
    HOSPITAL_IMPORT_PKG.DISPLAY_IMPORT_REPORT(1);
END;
/

--check_backup_tables
SELECT TABLE_NAME
FROM USER_TABLES
WHERE TABLE_NAME IN (
    'CLEAN_HOSPITAL_OPD_BACKUP',
    'HOSPITAL_DATA_REJECTS_BACKUP',
    'HOSPITAL_IMPORT_LOG_BACKUP'
)
ORDER BY TABLE_NAME;

--backup_hospital_data
-- 1. Back up the cleaned dataset
CREATE TABLE CLEAN_HOSPITAL_OPD_BACKUP AS
SELECT *
FROM CLEAN_HOSPITAL_OPD;

-- 2. Back up rejected records
CREATE TABLE HOSPITAL_DATA_REJECTS_BACKUP AS
SELECT *
FROM HOSPITAL_DATA_REJECTS;

-- 3. Back up import history
CREATE TABLE HOSPITAL_IMPORT_LOG_BACKUP AS
SELECT *
FROM HOSPITAL_IMPORT_LOG;

--verify_hospital_backups
SELECT 'CLEAN_HOSPITAL_OPD' AS TABLE_NAME,
       (SELECT COUNT(*) FROM CLEAN_HOSPITAL_OPD) AS ORIGINAL_COUNT,
       (SELECT COUNT(*) FROM CLEAN_HOSPITAL_OPD_BACKUP) AS BACKUP_COUNT
FROM DUAL

UNION ALL

SELECT 'HOSPITAL_DATA_REJECTS',
       (SELECT COUNT(*) FROM HOSPITAL_DATA_REJECTS),
       (SELECT COUNT(*) FROM HOSPITAL_DATA_REJECTS_BACKUP)
FROM DUAL

UNION ALL

SELECT 'HOSPITAL_IMPORT_LOG',
       (SELECT COUNT(*) FROM HOSPITAL_IMPORT_LOG),
       (SELECT COUNT(*) FROM HOSPITAL_IMPORT_LOG_BACKUP)
FROM DUAL;

--check_hospital_columns

SELECT TABLE_NAME,
       COLUMN_ID,
       COLUMN_NAME,
       DATA_TYPE,
       DATA_LENGTH,
       NULLABLE
FROM USER_TAB_COLUMNS
WHERE TABLE_NAME IN (
    'STG_HOSPITAL_OPD',
    'CLEAN_HOSPITAL_OPD'
)
ORDER BY TABLE_NAME, COLUMN_ID;

--inspect_rejection_records
SELECT
    REJECT_ID,
    RECORD_NO,
    REJECTION_REASON,
    SOURCE_TABLE,
    REJECTED_AT
FROM HOSPITAL_DATA_REJECTS
ORDER BY RECORD_NO;

---test_duplicate_detection
SELECT
    RECORD_NO,
    DUPLICATE_RANK,
    ORIGINAL_RECORD_NO
FROM (
    SELECT
        RECORD_NO,
        ROW_NUMBER() OVER (
            PARTITION BY
                PATIENT_ID,
                UNNAMED_2,
                APPOINTMENT_ID,
                APPOINTMENT_START_DATETIME,
                PRESCRIPTION_DOCTOR_ID,
                PRESCRIPTION_DOCTOR_NAME,
                PRESCRIPTION_ORDER_ID,
                PRESCRIPTION_START_DATETIME,
                PRESCRIPTION_END_DATETIME,
                LAB_ID,
                LAB_NAME,
                LAB_START_DATETIME,
                LAB_END_DATETIME,
                IMAGING_REQUEST_ID,
                IMAGING_RESULT_ID,
                IMAGING_NAME,
                IMAGING_START_DATETIME,
                IMAGING_END_DATETIME,
                PHARMACY_SALE_LINE_ID,
                MEDICINE_NAME,
                PHARMACY_START_DATETIME,
                PHARMACY_END_DATETIME,
                FLOW_CODE,
                FLOW_NAME
            ORDER BY RECORD_NO
        ) AS DUPLICATE_RANK,

        FIRST_VALUE(RECORD_NO) OVER (
            PARTITION BY
                PATIENT_ID,
                UNNAMED_2,
                APPOINTMENT_ID,
                APPOINTMENT_START_DATETIME,
                PRESCRIPTION_DOCTOR_ID,
                PRESCRIPTION_DOCTOR_NAME,
                PRESCRIPTION_ORDER_ID,
                PRESCRIPTION_START_DATETIME,
                PRESCRIPTION_END_DATETIME,
                LAB_ID,
                LAB_NAME,
                LAB_START_DATETIME,
                LAB_END_DATETIME,
                IMAGING_REQUEST_ID,
                IMAGING_RESULT_ID,
                IMAGING_NAME,
                IMAGING_START_DATETIME,
                IMAGING_END_DATETIME,
                PHARMACY_SALE_LINE_ID,
                MEDICINE_NAME,
                PHARMACY_START_DATETIME,
                PHARMACY_END_DATETIME,
                FLOW_CODE,
                FLOW_NAME
            ORDER BY RECORD_NO
        ) AS ORIGINAL_RECORD_NO

    FROM STG_HOSPITAL_OPD
)
WHERE DUPLICATE_RANK > 1
ORDER BY RECORD_NO;

--check_mandatory_fields
SELECT
    COUNT(*) AS TOTAL_RECORDS,

    SUM(
        CASE WHEN PATIENT_ID IS NULL
             THEN 1 ELSE 0 END
    ) AS MISSING_PATIENT_ID,

    SUM(
        CASE WHEN APPOINTMENT_ID IS NULL
             THEN 1 ELSE 0 END
    ) AS MISSING_APPOINTMENT_ID,

    SUM(
        CASE WHEN APPOINTMENT_START_DATETIME IS NULL
             OR TRIM(APPOINTMENT_START_DATETIME) IS NULL
             THEN 1 ELSE 0 END
    ) AS MISSING_APPOINTMENT_DATE

FROM STG_HOSPITAL_OPD;

--check_appointment_date_validity
SELECT
    COUNT(*) AS TOTAL_RECORDS,

    SUM(
        CASE
            WHEN VALIDATE_CONVERSION(
                APPOINTMENT_START_DATETIME
                AS TIMESTAMP,
                'MM/DD/YYYY HH24:MI'
            ) = 1
            THEN 1
            ELSE 0
        END
    ) AS VALID_APPOINTMENT_DATES,

    SUM(
        CASE
            WHEN VALIDATE_CONVERSION(
                APPOINTMENT_START_DATETIME
                AS TIMESTAMP,
                'MM/DD/YYYY HH24:MI'
            ) = 0
            THEN 1
            ELSE 0
        END
    ) AS INVALID_APPOINTMENT_DATES

FROM STG_HOSPITAL_OPD;

--check_workflow_distribution
SELECT
    FLOW_CODE,
    FLOW_NAME,
    COUNT(*) AS TOTAL_RECORDS,
    SUM(
        CASE
            WHEN FLOW_CODE = 1
                 AND LAB_ID IS NULL
                 AND IMAGING_REQUEST_ID IS NULL
                 AND PHARMACY_SALE_LINE_ID IS NULL
            THEN 1

            WHEN FLOW_CODE = 2
                 AND LAB_ID IS NOT NULL
                 AND IMAGING_REQUEST_ID IS NULL
                 AND PHARMACY_SALE_LINE_ID IS NULL
            THEN 1

            WHEN FLOW_CODE = 3
                 AND LAB_ID IS NULL
                 AND IMAGING_REQUEST_ID IS NOT NULL
                 AND PHARMACY_SALE_LINE_ID IS NULL
            THEN 1

            WHEN FLOW_CODE = 4
                 AND LAB_ID IS NULL
                 AND IMAGING_REQUEST_ID IS NULL
                 AND PHARMACY_SALE_LINE_ID IS NOT NULL
            THEN 1

            WHEN FLOW_CODE = 5
                 AND LAB_ID IS NOT NULL
                 AND IMAGING_REQUEST_ID IS NOT NULL
                 AND PHARMACY_SALE_LINE_ID IS NULL
            THEN 1

            WHEN FLOW_CODE = 6
                 AND LAB_ID IS NOT NULL
                 AND IMAGING_REQUEST_ID IS NULL
                 AND PHARMACY_SALE_LINE_ID IS NOT NULL
            THEN 1

            WHEN FLOW_CODE = 7
                 AND LAB_ID IS NULL
                 AND IMAGING_REQUEST_ID IS NOT NULL
                 AND PHARMACY_SALE_LINE_ID IS NOT NULL
            THEN 1

            ELSE 0
        END
    ) AS VALID_RECORDS
FROM STG_HOSPITAL_OPD
GROUP BY FLOW_CODE, FLOW_NAME
ORDER BY FLOW_CODE;
--check_doctor_validation
SELECT
    COUNT(*) AS TOTAL_RECORDS,

    SUM(
        CASE WHEN PRESCRIPTION_DOCTOR_ID IS NULL
             THEN 1 ELSE 0 END
    ) AS MISSING_DOCTOR_IDS,

    SUM(
        CASE WHEN PRESCRIPTION_DOCTOR_NAME IS NULL
             OR TRIM(PRESCRIPTION_DOCTOR_NAME) IS NULL
             THEN 1 ELSE 0 END
    ) AS MISSING_DOCTOR_NAMES,

    SUM(
        CASE
            WHEN PRESCRIPTION_DOCTOR_ID IS NULL
              OR PRESCRIPTION_DOCTOR_NAME IS NULL
              OR TRIM(PRESCRIPTION_DOCTOR_NAME) IS NULL
            THEN 1 ELSE 0
        END
    ) AS INVALID_DOCTOR_RECORDS

FROM STG_HOSPITAL_OPD;

--create_hospital_validation_view

CREATE OR REPLACE VIEW HOSPITAL_IMPORT_VALIDATION_V AS
SELECT
    R.*,

    CASE
        WHEN DUPLICATE_RANK > 1 THEN
            'Exact duplicate of record ' || ORIGINAL_RECORD_NO

        WHEN PATIENT_ID IS NULL THEN
            'Missing patient ID'

        WHEN APPOINTMENT_ID IS NULL THEN
            'Missing appointment ID'

        WHEN APPOINTMENT_START_DATETIME IS NULL
          OR TRIM(APPOINTMENT_START_DATETIME) IS NULL THEN
            'Missing appointment start date'

        WHEN VALIDATE_CONVERSION(
            APPOINTMENT_START_DATETIME
            AS TIMESTAMP,
            'MM/DD/YYYY HH24:MI'
        ) = 0 THEN
            'Invalid appointment start date'

        WHEN PRESCRIPTION_DOCTOR_ID IS NULL THEN
            'Missing doctor ID'

        WHEN PRESCRIPTION_DOCTOR_NAME IS NULL
          OR TRIM(PRESCRIPTION_DOCTOR_NAME) IS NULL THEN
            'Missing doctor name'

        WHEN NOT (
            (FLOW_CODE = 1 AND LAB_ID IS NULL
                AND IMAGING_REQUEST_ID IS NULL
                AND PHARMACY_SALE_LINE_ID IS NULL)

            OR (FLOW_CODE = 2 AND LAB_ID IS NOT NULL
                AND IMAGING_REQUEST_ID IS NULL
                AND PHARMACY_SALE_LINE_ID IS NULL)

            OR (FLOW_CODE = 3 AND LAB_ID IS NULL
                AND IMAGING_REQUEST_ID IS NOT NULL
                AND PHARMACY_SALE_LINE_ID IS NULL)

            OR (FLOW_CODE = 4 AND LAB_ID IS NULL
                AND IMAGING_REQUEST_ID IS NULL
                AND PHARMACY_SALE_LINE_ID IS NOT NULL)

            OR (FLOW_CODE = 5 AND LAB_ID IS NOT NULL
                AND IMAGING_REQUEST_ID IS NOT NULL
                AND PHARMACY_SALE_LINE_ID IS NULL)

            OR (FLOW_CODE = 6 AND LAB_ID IS NOT NULL
                AND IMAGING_REQUEST_ID IS NULL
                AND PHARMACY_SALE_LINE_ID IS NOT NULL)

            OR (FLOW_CODE = 7 AND LAB_ID IS NULL
                AND IMAGING_REQUEST_ID IS NOT NULL
                AND PHARMACY_SALE_LINE_ID IS NOT NULL)
        ) THEN
            'Invalid workflow code or service combination'

        ELSE NULL
    END AS REJECTION_REASON

FROM (
    SELECT
        S.*,

        ROW_NUMBER() OVER (
            PARTITION BY
                PATIENT_ID,
                UNNAMED_2,
                APPOINTMENT_ID,
                APPOINTMENT_START_DATETIME,
                PRESCRIPTION_DOCTOR_ID,
                PRESCRIPTION_DOCTOR_NAME,
                PRESCRIPTION_ORDER_ID,
                PRESCRIPTION_START_DATETIME,
                PRESCRIPTION_END_DATETIME,
                LAB_ID,
                LAB_NAME,
                LAB_START_DATETIME,
                LAB_END_DATETIME,
                IMAGING_REQUEST_ID,
                IMAGING_RESULT_ID,
                IMAGING_NAME,
                IMAGING_START_DATETIME,
                IMAGING_END_DATETIME,
                PHARMACY_SALE_LINE_ID,
                MEDICINE_NAME,
                PHARMACY_START_DATETIME,
                PHARMACY_END_DATETIME,
                FLOW_CODE,
                FLOW_NAME
            ORDER BY RECORD_NO
        ) AS DUPLICATE_RANK,

        FIRST_VALUE(RECORD_NO) OVER (
            PARTITION BY
                PATIENT_ID,
                UNNAMED_2,
                APPOINTMENT_ID,
                APPOINTMENT_START_DATETIME,
                PRESCRIPTION_DOCTOR_ID,
                PRESCRIPTION_DOCTOR_NAME,
                PRESCRIPTION_ORDER_ID,
                PRESCRIPTION_START_DATETIME,
                PRESCRIPTION_END_DATETIME,
                LAB_ID,
                LAB_NAME,
                LAB_START_DATETIME,
                LAB_END_DATETIME,
                IMAGING_REQUEST_ID,
                IMAGING_RESULT_ID,
                IMAGING_NAME,
                IMAGING_START_DATETIME,
                IMAGING_END_DATETIME,
                PHARMACY_SALE_LINE_ID,
                MEDICINE_NAME,
                PHARMACY_START_DATETIME,
                PHARMACY_END_DATETIME,
                FLOW_CODE,
                FLOW_NAME
            ORDER BY RECORD_NO
        ) AS ORIGINAL_RECORD_NO

    FROM STG_HOSPITAL_OPD S
) R;

--test_validation_view
SELECT
    CASE
        WHEN REJECTION_REASON IS NULL THEN 'ACCEPTED'
        ELSE 'REJECTED'
    END AS VALIDATION_STATUS,
    COUNT(*) AS TOTAL_RECORDS
FROM HOSPITAL_IMPORT_VALIDATION_V
GROUP BY
    CASE
        WHEN REJECTION_REASON IS NULL THEN 'ACCEPTED'
        ELSE 'REJECTED'
    END
ORDER BY VALIDATION_STATUS;

SELECT
    RECORD_NO,
    REJECTION_REASON
FROM HOSPITAL_IMPORT_VALIDATION_V
WHERE REJECTION_REASON IS NOT NULL
ORDER BY RECORD_NO;

--automated_hospital_import

CREATE OR REPLACE PACKAGE BODY HOSPITAL_IMPORT_PKG AS

    PROCEDURE IMPORT_HOSPITAL_DATA IS
        V_IMPORT_ID NUMBER;
        V_TOTAL     NUMBER;
        V_ACCEPTED  NUMBER;
        V_REJECTED  NUMBER;
        V_ERROR     VARCHAR2(1000);
    BEGIN
        -- 1. Create import log
        INSERT INTO HOSPITAL_IMPORT_LOG (
            SOURCE_TABLE,
            IMPORT_STATUS,
            IMPORT_REMARKS
        )
        VALUES (
            'STG_HOSPITAL_OPD',
            'STARTED',
            'Automated hospital data import started.'
        )
        RETURNING IMPORT_ID INTO V_IMPORT_ID;

        COMMIT;

        -- 2. Calculate validation results
        SELECT
            COUNT(*),
            COUNT(CASE WHEN REJECTION_REASON IS NULL THEN 1 END),
            COUNT(CASE WHEN REJECTION_REASON IS NOT NULL THEN 1 END)
        INTO
            V_TOTAL,
            V_ACCEPTED,
            V_REJECTED
        FROM HOSPITAL_IMPORT_VALIDATION_V;

        -- 3. Record rejected records without duplicates
        INSERT INTO HOSPITAL_DATA_REJECTS (
            RECORD_NO,
            REJECTION_REASON,
            SOURCE_TABLE
        )
        SELECT
            V.RECORD_NO,
            V.REJECTION_REASON,
            'STG_HOSPITAL_OPD'
        FROM HOSPITAL_IMPORT_VALIDATION_V V
        WHERE V.REJECTION_REASON IS NOT NULL
          AND NOT EXISTS (
              SELECT 1
              FROM HOSPITAL_DATA_REJECTS R
              WHERE R.RECORD_NO = V.RECORD_NO
                AND R.SOURCE_TABLE = 'STG_HOSPITAL_OPD'
          );

        -- 4. Refresh clean table
        DELETE FROM CLEAN_HOSPITAL_OPD;

        INSERT INTO CLEAN_HOSPITAL_OPD (
            RECORD_NO,
            PATIENT_ID,
            UNNAMED_2,
            APPOINTMENT_ID,
            APPOINTMENT_START_DATETIME,
            PRESCRIPTION_DOCTOR_ID,
            PRESCRIPTION_DOCTOR_NAME,
            PRESCRIPTION_ORDER_ID,
            PRESCRIPTION_START_DATETIME,
            PRESCRIPTION_END_DATETIME,
            LAB_ID,
            LAB_NAME,
            LAB_START_DATETIME,
            LAB_END_DATETIME,
            IMAGING_REQUEST_ID,
            IMAGING_RESULT_ID,
            IMAGING_NAME,
            IMAGING_START_DATETIME,
            IMAGING_END_DATETIME,
            PHARMACY_SALE_LINE_ID,
            MEDICINE_NAME,
            PHARMACY_START_DATETIME,
            PHARMACY_END_DATETIME,
            FLOW_CODE,
            FLOW_NAME,
            IMPORTED_AT,
            DUPLICATE_RANK
        )
        SELECT
            RECORD_NO,
            PATIENT_ID,
            UNNAMED_2,
            APPOINTMENT_ID,
            APPOINTMENT_START_DATETIME,
            PRESCRIPTION_DOCTOR_ID,
            PRESCRIPTION_DOCTOR_NAME,
            PRESCRIPTION_ORDER_ID,
            PRESCRIPTION_START_DATETIME,
            PRESCRIPTION_END_DATETIME,
            LAB_ID,
            LAB_NAME,
            LAB_START_DATETIME,
            LAB_END_DATETIME,
            IMAGING_REQUEST_ID,
            IMAGING_RESULT_ID,
            IMAGING_NAME,
            IMAGING_START_DATETIME,
            IMAGING_END_DATETIME,
            PHARMACY_SALE_LINE_ID,
            MEDICINE_NAME,
            PHARMACY_START_DATETIME,
            PHARMACY_END_DATETIME,
            FLOW_CODE,
            FLOW_NAME,
            IMPORTED_AT,
            DUPLICATE_RANK
        FROM HOSPITAL_IMPORT_VALIDATION_V
        WHERE REJECTION_REASON IS NULL;

        -- 5. Complete import report
        UPDATE HOSPITAL_IMPORT_LOG
        SET TOTAL_RECORDS = V_TOTAL,
            ACCEPTED_RECORDS = V_ACCEPTED,
            REJECTED_RECORDS = V_REJECTED,
            IMPORT_STATUS = 'COMPLETED',
            IMPORT_FINISHED_AT = SYSTIMESTAMP,
            IMPORT_REMARKS =
                'Automated import completed. Validation, duplicate '
                || 'detection, rejection logging and clean loading succeeded.'
        WHERE IMPORT_ID = V_IMPORT_ID;

        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Automated import completed.');
        DBMS_OUTPUT.PUT_LINE('Import ID: ' || V_IMPORT_ID);
        DBMS_OUTPUT.PUT_LINE('Total records: ' || V_TOTAL);
        DBMS_OUTPUT.PUT_LINE('Accepted records: ' || V_ACCEPTED);
        DBMS_OUTPUT.PUT_LINE('Rejected records: ' || V_REJECTED);

    EXCEPTION
    WHEN OTHERS THEN
        V_ERROR := SUBSTR(SQLERRM, 1, 1000);

        ROLLBACK;

        IF V_IMPORT_ID IS NOT NULL THEN
            UPDATE HOSPITAL_IMPORT_LOG
            SET IMPORT_STATUS = 'FAILED',
                IMPORT_FINISHED_AT = SYSTIMESTAMP,
                IMPORT_REMARKS = V_ERROR
            WHERE IMPORT_ID = V_IMPORT_ID;

            COMMIT;
        END IF;

        RAISE;
END IMPORT_HOSPITAL_DATA;


    PROCEDURE DISPLAY_IMPORT_REPORT (
        P_IMPORT_ID IN HOSPITAL_IMPORT_LOG.IMPORT_ID%TYPE
    ) IS
        V_LOG HOSPITAL_IMPORT_LOG%ROWTYPE;
    BEGIN
        SELECT *
        INTO V_LOG
        FROM HOSPITAL_IMPORT_LOG
        WHERE IMPORT_ID = P_IMPORT_ID;

        DBMS_OUTPUT.PUT_LINE('========== HOSPITAL IMPORT REPORT ==========');
        DBMS_OUTPUT.PUT_LINE('Import ID: ' || V_LOG.IMPORT_ID);
        DBMS_OUTPUT.PUT_LINE('Source: ' || V_LOG.SOURCE_TABLE);
        DBMS_OUTPUT.PUT_LINE('Total records: ' || V_LOG.TOTAL_RECORDS);
        DBMS_OUTPUT.PUT_LINE('Accepted records: ' || V_LOG.ACCEPTED_RECORDS);
        DBMS_OUTPUT.PUT_LINE('Rejected records: ' || V_LOG.REJECTED_RECORDS);
        DBMS_OUTPUT.PUT_LINE('Status: ' || V_LOG.IMPORT_STATUS);
        DBMS_OUTPUT.PUT_LINE('Started: ' || V_LOG.IMPORT_STARTED_AT);
        DBMS_OUTPUT.PUT_LINE('Finished: ' || V_LOG.IMPORT_FINISHED_AT);
        DBMS_OUTPUT.PUT_LINE('Remarks: ' || V_LOG.IMPORT_REMARKS);
        DBMS_OUTPUT.PUT_LINE('============================================');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE(
                'No import report found for ID ' || P_IMPORT_ID
            );
    END DISPLAY_IMPORT_REPORT;

END HOSPITAL_IMPORT_PKG;
/

--run_automated_hospital_import

SET SERVEROUTPUT ON;

BEGIN
    HOSPITAL_IMPORT_PKG.IMPORT_HOSPITAL_DATA;
END;
/

--verify_automated_import
SET SERVEROUTPUT ON;

-- Display the latest import report
BEGIN
    HOSPITAL_IMPORT_PKG.DISPLAY_IMPORT_REPORT(3);
END;
/

-- Verify final table counts
SELECT
    (SELECT COUNT(*) FROM STG_HOSPITAL_OPD)
        AS STAGING_RECORDS,

    (SELECT COUNT(*) FROM CLEAN_HOSPITAL_OPD)
        AS CLEAN_RECORDS,

    (SELECT COUNT(*) FROM HOSPITAL_DATA_REJECTS)
        AS REJECTED_RECORDS
FROM DUAL;

-- Verify rejected records were not duplicated
SELECT
    RECORD_NO,
    COUNT(*) AS REJECTION_ENTRIES
FROM HOSPITAL_DATA_REJECTS
GROUP BY RECORD_NO
HAVING COUNT(*) > 1;

--test_repeat_import
SET SERVEROUTPUT ON;

BEGIN
    HOSPITAL_IMPORT_PKG.IMPORT_HOSPITAL_DATA;
END;
/

SELECT
    (SELECT COUNT(*) FROM CLEAN_HOSPITAL_OPD)
        AS CLEAN_RECORDS,
    (SELECT COUNT(*) FROM HOSPITAL_DATA_REJECTS)
        AS REJECTED_RECORDS,
    (SELECT COUNT(DISTINCT RECORD_NO)
       FROM HOSPITAL_DATA_REJECTS)
        AS UNIQUE_REJECTED_RECORDS
FROM DUAL;
---inspect dqms integration
SELECT
    TABLE_NAME,
    COLUMN_ID,
    COLUMN_NAME,
    DATA_TYPE,
    NULLABLE
FROM USER_TAB_COLUMNS
WHERE TABLE_NAME IN (
    'PATIENTS',
    'APPOINTMENTS',
    'STAFF',
    'QUEUE_TICKETS',
    'QUEUE_HISTORY'
)
ORDER BY TABLE_NAME, COLUMN_ID;

-- 1. Check patient table constraints
SELECT
    CONSTRAINT_NAME,
    CONSTRAINT_TYPE,
    SEARCH_CONDITION
FROM USER_CONSTRAINTS
WHERE TABLE_NAME = 'PATIENTS';

-- 2. Check existing patient records and IDs
SELECT
    COUNT(*) AS TOTAL_PATIENTS,
    MIN(PATIENT_ID) AS MIN_PATIENT_ID,
    MAX(PATIENT_ID) AS MAX_PATIENT_ID
FROM PATIENTS;

-- 3. Check triggers attached to PATIENTS
SELECT
    TRIGGER_NAME,
    STATUS,
    TRIGGERING_EVENT
FROM USER_TRIGGERS
WHERE TABLE_NAME = 'PATIENTS';

-- 4. Check patient-related sequences
SELECT SEQUENCE_NAME
FROM USER_SEQUENCES
WHERE SEQUENCE_NAME LIKE '%PATIENT%';
