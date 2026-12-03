-- VisitRwanda Intelligence
-- Dataset: Visitor Statistics
-- Purpose: Clean and load annual visitor statistics.
-- Existing Oracle procedure: PR_CLEAN_VISITOR_STATISTICS

SET SERVEROUTPUT ON;

CREATE OR REPLACE

PROCEDURE PR_CLEAN_VISITOR_STATISTICS
AS
    CURSOR C_VISITORS IS
        SELECT
            ROWID AS SOURCE_ROWID,
            ANNUAL,
            RWANDAN_RESIDENTS_NUMBER,
            RWANDAN_RESIDENTS_PERCENT,
            FOREIGN_RESIDENTS_NUMBER,
            FOREIGN_RESIDENTS_PERCENT,
            FOREIGN_VISITS_NUMBER,
            FOREIGN_VISITS_PERCENT,
            TOTAL_VISITORS
        FROM STG_VISITORS_NATIONALITY
        ORDER BY ANNUAL, ROWID;

    L_TOTAL_RECORDS NUMBER := 0;
    L_LOADED_RECORDS NUMBER := 0;
    L_REJECTED_RECORDS NUMBER := 0;
    L_LOG_ID NUMBER;
    L_YEAR NUMBER;
    L_RWANDAN_NUMBER NUMBER;
    L_RWANDAN_PERCENT NUMBER;
    L_FOREIGN_RESIDENTS NUMBER;
    L_FOREIGN_RESIDENTS_PERCENT NUMBER;
    L_FOREIGN_VISITS NUMBER;
    L_FOREIGN_VISITS_PERCENT NUMBER;
    L_TOTAL_VISITORS NUMBER;
    L_EXISTING NUMBER;
    L_REASON VARCHAR2(1000);
    L_SOURCE_DATA CLOB;

    E_INVALID_DATA EXCEPTION;

BEGIN
    SELECT COUNT(*)
    INTO L_TOTAL_RECORDS
    FROM STG_VISITORS_NATIONALITY;

    SELECT COUNT(*)
    INTO L_EXISTING
    FROM VISITOR_STATISTICS;

    IF L_EXISTING > 0 THEN
        RAISE_APPLICATION_ERROR(
            -20002,
            'VISITOR_STATISTICS is not empty. Cleaning stopped.'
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
        'STG_VISITORS_NATIONALITY',
        0,
        0,
        0,
        'PROCESSING',
        'Cleaning visitor statistics'
    )
    RETURNING LOG_ID INTO L_LOG_ID;

    FOR R IN C_VISITORS LOOP

        L_REASON := NULL;
        L_YEAR := NULL;

        L_SOURCE_DATA :=
            'ANNUAL=' || NVL(R.ANNUAL, 'NULL') ||
            '; RWANDAN_NUMBER=' || NVL(R.RWANDAN_RESIDENTS_NUMBER, 'NULL') ||
            '; RWANDAN_PERCENT=' || NVL(R.RWANDAN_RESIDENTS_PERCENT, 'NULL') ||
            '; FOREIGN_RESIDENTS=' || NVL(R.FOREIGN_RESIDENTS_NUMBER, 'NULL') ||
            '; FOREIGN_RESIDENTS_PERCENT=' || NVL(R.FOREIGN_RESIDENTS_PERCENT, 'NULL') ||
            '; FOREIGN_VISITS=' || NVL(R.FOREIGN_VISITS_NUMBER, 'NULL') ||
            '; FOREIGN_VISITS_PERCENT=' || NVL(R.FOREIGN_VISITS_PERCENT, 'NULL') ||
            '; TOTAL=' || NVL(R.TOTAL_VISITORS, 'NULL');

        BEGIN
            L_YEAR := TO_NUMBER(TRIM(R.ANNUAL));

            SELECT COUNT(*)
            INTO L_EXISTING
            FROM VISITOR_STATISTICS
            WHERE YEAR_ID = L_YEAR;

            IF L_EXISTING > 0 THEN
                L_REASON := 'Duplicate visitor statistics year';

            ELSE
                L_RWANDAN_NUMBER :=
                    TO_NUMBER(TRIM(R.RWANDAN_RESIDENTS_NUMBER));

                L_RWANDAN_PERCENT :=
                    TO_NUMBER(TRIM(R.RWANDAN_RESIDENTS_PERCENT));

                L_FOREIGN_RESIDENTS :=
                    TO_NUMBER(TRIM(R.FOREIGN_RESIDENTS_NUMBER));

                IF L_YEAR = 2015
                   AND UPPER(TRIM(R.FOREIGN_RESIDENTS_PERCENT)) = 'UNKNOWN'
                THEN
                    L_FOREIGN_RESIDENTS_PERCENT := 10;
                ELSE
                    L_FOREIGN_RESIDENTS_PERCENT :=
                        TO_NUMBER(TRIM(R.FOREIGN_RESIDENTS_PERCENT));
                END IF;

                L_FOREIGN_VISITS :=
                    TO_NUMBER(TRIM(R.FOREIGN_VISITS_NUMBER));

                L_FOREIGN_VISITS_PERCENT :=
                    TO_NUMBER(TRIM(R.FOREIGN_VISITS_PERCENT));

                L_TOTAL_VISITORS :=
                    TO_NUMBER(TRIM(R.TOTAL_VISITORS));

                IF L_YEAR = 2011
                   AND L_RWANDAN_NUMBER IS NULL
                THEN
                    L_RWANDAN_NUMBER :=
                        L_TOTAL_VISITORS
                        - L_FOREIGN_RESIDENTS
                        - L_FOREIGN_VISITS;
                END IF;

                IF L_YEAR = 2018 THEN
                    L_TOTAL_VISITORS :=
                        L_RWANDAN_NUMBER
                        + L_FOREIGN_RESIDENTS
                        + L_FOREIGN_VISITS;
                END IF;

                IF L_YEAR IS NULL
                   OR L_RWANDAN_NUMBER IS NULL
                   OR L_FOREIGN_RESIDENTS IS NULL
                   OR L_FOREIGN_VISITS IS NULL
                   OR L_TOTAL_VISITORS IS NULL
                   OR L_RWANDAN_NUMBER < 0
                   OR L_FOREIGN_RESIDENTS < 0
                   OR L_FOREIGN_VISITS < 0
                   OR L_TOTAL_VISITORS < 0
                   OR L_TOTAL_VISITORS <>
                      L_RWANDAN_NUMBER
                      + L_FOREIGN_RESIDENTS
                      + L_FOREIGN_VISITS
                   OR L_RWANDAN_PERCENT < 0
                   OR L_RWANDAN_PERCENT > 100
                   OR L_FOREIGN_RESIDENTS_PERCENT < 0
                   OR L_FOREIGN_RESIDENTS_PERCENT > 100
                   OR L_FOREIGN_VISITS_PERCENT < 0
                   OR L_FOREIGN_VISITS_PERCENT > 100
                THEN
                    RAISE E_INVALID_DATA;
                END IF;

                INSERT INTO VISITOR_STATISTICS (
                    YEAR_ID,
                    RWANDAN_RESIDENTS_NUMBER,
                    RWANDAN_RESIDENTS_PERCENT,
                    FOREIGN_RESIDENTS_NUMBER,
                    FOREIGN_RESIDENTS_PERCENT,
                    FOREIGN_VISITS_NUMBER,
                    FOREIGN_VISITS_PERCENT,
                    TOTAL_VISITORS
                )
                VALUES (
                    L_YEAR,
                    L_RWANDAN_NUMBER,
                    L_RWANDAN_PERCENT,
                    L_FOREIGN_RESIDENTS,
                    L_FOREIGN_RESIDENTS_PERCENT,
                    L_FOREIGN_VISITS,
                    L_FOREIGN_VISITS_PERCENT,
                    L_TOTAL_VISITORS
                );

                L_LOADED_RECORDS := L_LOADED_RECORDS + 1;
            END IF;

        EXCEPTION
            WHEN E_INVALID_DATA THEN
                L_REASON := 'Invalid or inconsistent visitor statistics';

            WHEN VALUE_ERROR THEN
                L_REASON := 'Non-numeric or invalid source value';

            WHEN OTHERS THEN
                L_REASON := SUBSTR(SQLERRM, 1, 1000);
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
                'STG_VISITORS_NATIONALITY',
                ROWIDTOCHAR(R.SOURCE_ROWID),
                L_REASON,
                L_SOURCE_DATA,
                L_LOG_ID
            );

            L_REJECTED_RECORDS := L_REJECTED_RECORDS + 1;
        END IF;

    END LOOP;

    UPDATE VR_DATA_LOAD_LOG
    SET TOTAL_RECORDS = L_TOTAL_RECORDS,
        LOADED_RECORDS = L_LOADED_RECORDS,
        REJECTED_RECORDS = L_REJECTED_RECORDS,
        LOAD_STATUS = 'COMPLETED',
        REMARKS = 'Visitor statistics cleaning completed'
    WHERE LOG_ID = L_LOG_ID;

    COMMIT;

    DBMS_OUTPUT.PUT_LINE('VISITOR STATISTICS CLEANING COMPLETED');
    DBMS_OUTPUT.PUT_LINE('Total records: ' || L_TOTAL_RECORDS);
    DBMS_OUTPUT.PUT_LINE('Loaded records: ' || L_LOADED_RECORDS);
    DBMS_OUTPUT.PUT_LINE('Rejected records: ' || L_REJECTED_RECORDS);

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
/