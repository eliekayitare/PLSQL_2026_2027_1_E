
-- ============================================================
-- NTAIMS: ETL AUTHORIZATION CORRECTION
-- Purpose: Require an active SYSTEM_ADMINISTRATOR
--          before processing an import batch.
-- ============================================================

-- 1. Update the package specification
CREATE OR REPLACE PACKAGE NTAIMS_ETL_PKG AS

    PROCEDURE PROCESS_BATCH (
        P_BATCH_ID IN NUMBER,
        P_USER_ID  IN NUMBER
    );

END NTAIMS_ETL_PKG;
/

-- 2. Update the package body
CREATE OR REPLACE PACKAGE BODY NTAIMS_ETL_PKG AS

    PROCEDURE PROCESS_BATCH (
        P_BATCH_ID IN NUMBER,
        P_USER_ID  IN NUMBER
    )
    IS
        V_BATCH_STATUS VARCHAR2(30);
        V_PENDING      NUMBER;
        V_ACCEPTED     NUMBER := 0;
        V_REJECTED     NUMBER := 0;

        V_VALIDATION   VARCHAR2(32767);
        V_COLUMNS      VARCHAR2(32767);
        V_VALUES       VARCHAR2(32767);
        V_SQL          VARCHAR2(32767);

    BEGIN
        -- 0. Verify that the acting user is an active
        -- SYSTEM_ADMINISTRATOR before processing anything.
        NTAIMS_USER_SECURITY_PKG.CHECK_USER_ROLE(
            P_USER_ID,
            'SYSTEM_ADMINISTRATOR'
        );

        -- 1. Lock and verify the import batch.
        SELECT BATCH_STATUS
        INTO V_BATCH_STATUS
        FROM IMPORT_BATCHES
        WHERE BATCH_ID = P_BATCH_ID
        FOR UPDATE;

        IF V_BATCH_STATUS <> 'VALIDATING' THEN
            RAISE_APPLICATION_ERROR(
                -20101,
                'Batch must be in VALIDATING status.'
            );
        END IF;

        -- 2. Count pending records.
        SELECT COUNT(*)
        INTO V_PENDING
        FROM STAGING_TRAFFIC
        WHERE BATCH_ID = P_BATCH_ID
          AND PROCESSING_STATUS = 'PENDING';

        IF V_PENDING = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20102,
                'No pending records found for this batch.'
            );
        END IF;

        -- 3. Build numeric validation conditions.
        FOR C IN (
            SELECT COLUMN_NAME
            FROM USER_TAB_COLUMNS
            WHERE TABLE_NAME = 'TRAFFIC_RECORDS'
              AND DATA_TYPE IN ('NUMBER', 'BINARY_DOUBLE')
              AND COLUMN_NAME NOT IN (
                  'TRAFFIC_ID',
                  'STAGING_ID',
                  'BATCH_ID'
              )
            ORDER BY COLUMN_ID
        )
        LOOP
            IF V_VALIDATION IS NOT NULL THEN
                V_VALIDATION := V_VALIDATION || ' OR ';
            END IF;

            V_VALIDATION := V_VALIDATION ||
                '(s.' || C.COLUMN_NAME ||
                ' IS NOT NULL AND VALIDATE_CONVERSION(' ||
                'TRIM(s.' || C.COLUMN_NAME ||
                ') AS NUMBER) = 0)';
        END LOOP;

        -- 4. Reject invalid numeric values or missing labels.
        V_SQL :=
            'UPDATE STAGING_TRAFFIC s ' ||
            'SET PROCESSING_STATUS = ''REJECTED'', ' ||
            'REJECTION_REASON = ' ||
            '''Invalid numeric value or missing actual label.'' ' ||
            'WHERE BATCH_ID = :b ' ||
            'AND PROCESSING_STATUS = ''PENDING'' ' ||
            'AND (NVL(TRIM(ACTUAL_LABEL), ''#'') = ''#'' ' ||
            'OR (' || V_VALIDATION || '))';

        EXECUTE IMMEDIATE V_SQL USING P_BATCH_ID;

        V_REJECTED := SQL%ROWCOUNT;

        -- 5. Build warehouse columns and correct conversions.
        FOR C IN (
            SELECT COLUMN_NAME, DATA_TYPE
            FROM USER_TAB_COLUMNS
            WHERE TABLE_NAME = 'TRAFFIC_RECORDS'
              AND DATA_TYPE IN ('NUMBER', 'BINARY_DOUBLE')
              AND COLUMN_NAME NOT IN (
                  'TRAFFIC_ID',
                  'STAGING_ID',
                  'BATCH_ID'
              )
            ORDER BY COLUMN_ID
        )
        LOOP
            IF V_COLUMNS IS NOT NULL THEN
                V_COLUMNS := V_COLUMNS || ',';
                V_VALUES  := V_VALUES || ',';
            END IF;

            V_COLUMNS := V_COLUMNS || C.COLUMN_NAME;

            IF C.DATA_TYPE = 'BINARY_DOUBLE' THEN
                V_VALUES := V_VALUES ||
                    'TO_BINARY_DOUBLE(NULLIF(TRIM(s.' ||
                    C.COLUMN_NAME || '), ''''))';
            ELSE
                V_VALUES := V_VALUES ||
                    'TO_NUMBER(NULLIF(TRIM(s.' ||
                    C.COLUMN_NAME || '), ''''))';
            END IF;
        END LOOP;

        -- 6. Insert valid records into the warehouse.
        -- TRAFFIC_ID is generated automatically by Oracle.
        -- CREATED_AT is supplied using SYSTIMESTAMP.

        V_SQL :=
            'INSERT INTO TRAFFIC_RECORDS (' ||
            'STAGING_ID, BATCH_ID, ' ||
            V_COLUMNS || ', ACTUAL_LABEL, CREATED_AT) ' ||
            'SELECT s.STAGING_ID, s.BATCH_ID, ' ||
            V_VALUES ||
            ', TRIM(s.ACTUAL_LABEL), SYSTIMESTAMP ' ||
            'FROM STAGING_TRAFFIC s ' ||
            'WHERE s.BATCH_ID = :b ' ||
            'AND s.PROCESSING_STATUS = ''PENDING''';

        EXECUTE IMMEDIATE V_SQL USING P_BATCH_ID;

        V_ACCEPTED := SQL%ROWCOUNT;

        -- 7. Mark successfully loaded rows as accepted.
        UPDATE STAGING_TRAFFIC
        SET PROCESSING_STATUS = 'ACCEPTED',
            REJECTION_REASON = NULL
        WHERE BATCH_ID = P_BATCH_ID
          AND PROCESSING_STATUS = 'PENDING';

        -- 8. Update the import batch summary.
        UPDATE IMPORT_BATCHES
        SET ACCEPTED_ROWS = V_ACCEPTED,
            REJECTED_ROWS = V_REJECTED,
            BATCH_STATUS =
                CASE
                    WHEN V_REJECTED > 0
                    THEN 'COMPLETED_WITH_ERRORS'
                    ELSE 'COMPLETED'
                END
        WHERE BATCH_ID = P_BATCH_ID;

        COMMIT;

        DBMS_OUTPUT.PUT_LINE('ETL PROCESS COMPLETED');
        DBMS_OUTPUT.PUT_LINE('Batch ID: ' || P_BATCH_ID);
        DBMS_OUTPUT.PUT_LINE('Accepted: ' || V_ACCEPTED);
        DBMS_OUTPUT.PUT_LINE('Rejected: ' || V_REJECTED);

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(
                -20103,
                'Import batch does not exist.'
            );

        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END PROCESS_BATCH;

END NTAIMS_ETL_PKG;
/

-- 3. Verify compilation
SELECT OBJECT_NAME,
       OBJECT_TYPE,
       STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'NTAIMS_ETL_PKG'
ORDER BY OBJECT_TYPE;

SHOW ERRORS PACKAGE NTAIMS_ETL_PKG;
SHOW ERRORS PACKAGE BODY NTAIMS_ETL_PKG;
