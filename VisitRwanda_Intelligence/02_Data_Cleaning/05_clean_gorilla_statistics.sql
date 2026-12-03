-- VisitRwanda Intelligence
-- Dataset: Gorilla Statistics
-- Purpose: Clean and load annual gorilla statistics.
-- Existing Oracle procedure: PR_CLEAN_GORILLA_STATISTICS

SET SERVEROUTPUT ON;

CREATE OR REPLACE

PROCEDURE PR_CLEAN_GORILLA_STATISTICS
AS
    CURSOR C_SOURCE IS
        SELECT
            ROWIDTOCHAR(S.ROWID) AS SOURCE_ROW_ID,
            S.YR,
            S.METRIC,
            S.VALUE
        FROM STG_GORILLA_STATISTICS S
        ORDER BY S.ROWID;

    L_LOG_ID          NUMBER;
    L_TOTAL           NUMBER := 0;
    L_LOADED          NUMBER := 0;
    L_REJECTED        NUMBER := 0;

    L_YEAR            NUMBER;
    L_YEAR_ID         NUMBER;
    L_METRIC_ID       NUMBER;
    L_VALUE           NUMBER;
    L_DUPLICATE_COUNT NUMBER;

    L_REASON          VARCHAR2(1000);
    L_ERROR_MESSAGE   VARCHAR2(1000);

BEGIN
    -- Create the load log.
    INSERT INTO VR_DATA_LOAD_LOG (
        DATASET_NAME,
        TOTAL_RECORDS,
        LOADED_RECORDS,
        REJECTED_RECORDS,
        LOAD_STATUS,
        REMARKS
    )
    VALUES (
        'GORILLA_STATISTICS',
        0,
        0,
        0,
        'RUNNING',
        'Cleaning annual gorilla statistics'
    )
    RETURNING LOG_ID INTO L_LOG_ID;

    FOR R IN C_SOURCE LOOP

        L_TOTAL := L_TOTAL + 1;
        L_REASON := NULL;
        L_YEAR := NULL;
        L_YEAR_ID := NULL;
        L_METRIC_ID := NULL;
        L_VALUE := NULL;

        -- 1. Check required fields.
        IF TRIM(R.YR) IS NULL
           OR TRIM(R.METRIC) IS NULL
        THEN
            L_REASON := 'Missing year or metric name';

        ELSIF TRIM(R.VALUE) IS NULL THEN
            L_REASON := 'Missing gorilla statistics value';
        END IF;

        -- 2. Convert and validate the year.
        IF L_REASON IS NULL THEN
            BEGIN
                L_YEAR := TO_NUMBER(TRIM(R.YR));

                IF L_YEAR <> TRUNC(L_YEAR) THEN
                    L_REASON := 'Year must be a whole number';
                ELSE
                    SELECT YEAR_ID
                    INTO L_YEAR_ID
                    FROM YEAR_DIMENSION
                    WHERE YEAR_ID = L_YEAR;
                END IF;

            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    L_REASON := 'Year not found in YEAR_DIMENSION';

                WHEN TOO_MANY_ROWS THEN
                    L_REASON := 'Duplicate year in YEAR_DIMENSION';

                WHEN OTHERS THEN
                    L_REASON := 'Invalid year: ' || SQLERRM;
            END;
        END IF;

        -- 3. Match the metric name to its lookup ID.
        IF L_REASON IS NULL THEN
            BEGIN
                SELECT METRIC_ID
                INTO L_METRIC_ID
                FROM TOURISM_METRIC
                WHERE UPPER(TRIM(METRIC_NAME)) =
                      UPPER(TRIM(R.METRIC));

            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    L_REASON := 'Metric not found in TOURISM_METRIC';

                WHEN TOO_MANY_ROWS THEN
                    L_REASON := 'Metric matches multiple lookup records';
            END;
        END IF;

        -- 4. Convert and validate the metric value.
        IF L_REASON IS NULL THEN
            BEGIN
                L_VALUE := TO_NUMBER(TRIM(R.VALUE));

                IF L_VALUE < 0 THEN
                    L_REASON := 'Negative gorilla statistics value';
                END IF;

            EXCEPTION
                WHEN OTHERS THEN
                    L_REASON := 'Gorilla statistics value is not numeric';
            END;
        END IF;

        -- 5. Check for an existing year and metric combination.
        IF L_REASON IS NULL THEN
            SELECT COUNT(*)
            INTO L_DUPLICATE_COUNT
            FROM GORILLA_STATISTICS
            WHERE YEAR_ID = L_YEAR_ID
              AND METRIC_ID = L_METRIC_ID;

            IF L_DUPLICATE_COUNT > 0 THEN
                L_REASON :=
                    'Duplicate year and gorilla metric record';
            END IF;
        END IF;

        -- 6. Load valid records.
        IF L_REASON IS NULL THEN
            BEGIN
                INSERT INTO GORILLA_STATISTICS (
                    YEAR_ID,
                    METRIC_ID,
                    VALUE
                )
                VALUES (
                    L_YEAR_ID,
                    L_METRIC_ID,
                    L_VALUE
                );

                L_LOADED := L_LOADED + 1;

            EXCEPTION
                WHEN OTHERS THEN
                    L_ERROR_MESSAGE := SQLERRM;
                    L_REASON := 'Insert failed: ' || L_ERROR_MESSAGE;
            END;
        END IF;

        -- 7. Preserve every rejected source record.
        IF L_REASON IS NOT NULL THEN

            INSERT INTO VR_DATA_REJECTIONS (
                DATASET_NAME,
                SOURCE_ROW_ID,
                REJECTION_REASON,
                REJECTED_DATA,
                LOG_ID
            )
            VALUES (
                'GORILLA_STATISTICS',
                R.SOURCE_ROW_ID,
                L_REASON,
                TO_CLOB(
                    'YR=' || NVL(R.YR, 'NULL') ||
                    '; METRIC=' || NVL(R.METRIC, 'NULL') ||
                    '; VALUE=' || NVL(R.VALUE, 'NULL')
                ),
                L_LOG_ID
            );

            L_REJECTED := L_REJECTED + 1;

        END IF;

    END LOOP;

    -- 8. Finalize the load log.
    UPDATE VR_DATA_LOAD_LOG
    SET TOTAL_RECORDS = L_TOTAL,
        LOADED_RECORDS = L_LOADED,
        REJECTED_RECORDS = L_REJECTED,
        LOAD_STATUS = 'COMPLETED',
        REMARKS = 'Gorilla statistics cleaning completed'
    WHERE LOG_ID = L_LOG_ID;

    COMMIT;

    DBMS_OUTPUT.PUT_LINE('GORILLA STATISTICS CLEANING COMPLETED');
    DBMS_OUTPUT.PUT_LINE('Total records: ' || L_TOTAL);
    DBMS_OUTPUT.PUT_LINE('Loaded records: ' || L_LOADED);
    DBMS_OUTPUT.PUT_LINE('Rejected records: ' || L_REJECTED);

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('CLEANING FAILED: ' || SQLERRM);
        RAISE;
END;
/