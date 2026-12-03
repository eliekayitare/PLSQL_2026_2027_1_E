-- VisitRwanda Intelligence
-- Dataset: Park Visits
-- Purpose: Clean and load park visitor statistics.
-- Existing Oracle procedure: PR_CLEAN_PARK_VISITS

SET SERVEROUTPUT ON;

CREATE OR REPLACE

PROCEDURE PR_CLEAN_PARK_VISITS
AS
    CURSOR C_PARK IS
        SELECT
            ROWID AS SOURCE_ROWID,
            YEAR,
            VOLCANOES_VISITORS,
            AKAGERA_VISITORS,
            NYUNGWE_VISITORS,
            TOTAL_VISITORS
        FROM STG_PARK_VISITS
        ORDER BY YEAR, ROWID;

    L_TOTAL_RECORDS NUMBER := 0;
    L_LOADED_RECORDS NUMBER := 0;
    L_REJECTED_RECORDS NUMBER := 0;
    L_LOG_ID NUMBER;
    L_YEAR NUMBER;
    L_VOLCANOES NUMBER;
    L_AKAGERA NUMBER;
    L_NYUNGWE NUMBER;
    L_TOTAL NUMBER;
    L_REASON VARCHAR2(1000);
    L_SOURCE_DATA CLOB;

    E_INVALID_DATA EXCEPTION;

BEGIN
    SELECT COUNT(*)
    INTO L_TOTAL_RECORDS
    FROM STG_PARK_VISITS;

    SELECT COUNT(*)
    INTO L_TOTAL
    FROM PARK_VISITS;

    IF L_TOTAL > 0 THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'PARK_VISITS is not empty. Cleaning procedure stopped.'
        );
    END IF;

    INSERT INTO VR_DATA_LOAD_LOG (
        DATASET_NAME,
        TOTAL_RECORDS,
        LOADED_RECORDS,
        REJECTED_RECORDS,
        LOAD_STATUS,
        REMARKS
    )
    VALUES (
        'STG_PARK_VISITS',
        0,
        0,
        0,
        'PROCESSING',
        'Cleaning and loading park visits'
    )
    RETURNING LOG_ID INTO L_LOG_ID;

    FOR R IN C_PARK LOOP
        L_YEAR := NULL;
        L_VOLCANOES := NULL;
        L_AKAGERA := NULL;
        L_NYUNGWE := NULL;
        L_TOTAL := NULL;
        L_REASON := NULL;

        L_SOURCE_DATA :=
            'YEAR=' || R.YEAR ||
            '; VOLCANOES=' || R.VOLCANOES_VISITORS ||
            '; AKAGERA=' || R.AKAGERA_VISITORS ||
            '; NYUNGWE=' || R.NYUNGWE_VISITORS ||
            '; TOTAL=' || R.TOTAL_VISITORS;

        BEGIN
            L_YEAR := TO_NUMBER(TRIM(R.YEAR));
            L_VOLCANOES := TO_NUMBER(TRIM(R.VOLCANOES_VISITORS));
            L_AKAGERA := TO_NUMBER(TRIM(R.AKAGERA_VISITORS));
            L_NYUNGWE := TO_NUMBER(TRIM(R.NYUNGWE_VISITORS));
            L_TOTAL := TO_NUMBER(TRIM(R.TOTAL_VISITORS));

            IF L_YEAR IS NULL
               OR L_VOLCANOES IS NULL
               OR L_TOTAL IS NULL THEN
                RAISE E_INVALID_DATA;
            END IF;

            IF L_YEAR = 2012 AND L_NYUNGWE IS NULL THEN
                L_NYUNGWE :=
                    L_TOTAL - L_VOLCANOES - L_AKAGERA;
            END IF;

            IF L_YEAR = 2016 AND L_AKAGERA < 0 THEN
                L_AKAGERA :=
                    L_TOTAL - L_VOLCANOES - L_NYUNGWE;
            END IF;

            IF L_YEAR = 2018 THEN
                L_TOTAL :=
                    L_VOLCANOES + L_AKAGERA + L_NYUNGWE;
            END IF;

            IF L_VOLCANOES < 0
               OR L_AKAGERA < 0
               OR L_NYUNGWE IS NULL
               OR L_NYUNGWE < 0
               OR L_TOTAL < 0
               OR L_TOTAL <>
                  L_VOLCANOES + L_AKAGERA + L_NYUNGWE THEN
                RAISE E_INVALID_DATA;
            END IF;

            INSERT INTO PARK_VISITS (
                VISIT_YEAR,
                VOLCANOES_VISITORS,
                AKAGERA_VISITORS,
                NYUNGWE_VISITORS,
                TOTAL_VISITORS
            )
            VALUES (
                L_YEAR,
                L_VOLCANOES,
                L_AKAGERA,
                L_NYUNGWE,
                L_TOTAL
            );

            L_LOADED_RECORDS := L_LOADED_RECORDS + 1;

        EXCEPTION
            WHEN DUP_VAL_ON_INDEX THEN
                L_REASON := 'Duplicate visit year';

            WHEN E_INVALID_DATA THEN
                L_REASON := 'Invalid or inconsistent park visit data';

            WHEN VALUE_ERROR THEN
                L_REASON := 'Non-numeric or invalid value';

            WHEN OTHERS THEN
                L_REASON := SQLERRM;
        END;

        IF L_REASON IS NOT NULL THEN
            INSERT INTO VR_DATA_REJECTIONS (
                DATASET_NAME,
                SOURCE_ROW_ID,
                REJECTION_REASON,
                REJECTED_DATA,
                LOG_ID
            )
            VALUES (
                'STG_PARK_VISITS',
                ROWIDTOCHAR(R.SOURCE_ROWID),
                L_REASON,
                L_SOURCE_DATA,
                L_LOG_ID
            );

            L_REJECTED_RECORDS :=
                L_REJECTED_RECORDS + 1;
        END IF;
    END LOOP;

    UPDATE VR_DATA_LOAD_LOG
    SET TOTAL_RECORDS = L_TOTAL_RECORDS,
        LOADED_RECORDS = L_LOADED_RECORDS,
        REJECTED_RECORDS = L_REJECTED_RECORDS,
        LOAD_STATUS = 'COMPLETED',
        REMARKS = 'Park visits cleaning completed'
    WHERE LOG_ID = L_LOG_ID;

    COMMIT;

    DBMS_OUTPUT.PUT_LINE('PARK VISITS CLEANING COMPLETED');
    DBMS_OUTPUT.PUT_LINE('Total records: ' || L_TOTAL_RECORDS);
    DBMS_OUTPUT.PUT_LINE('Loaded records: ' || L_LOADED_RECORDS);
    DBMS_OUTPUT.PUT_LINE('Rejected records: ' || L_REJECTED_RECORDS);

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
/
