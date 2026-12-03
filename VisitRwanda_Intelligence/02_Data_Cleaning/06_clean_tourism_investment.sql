-- VisitRwanda Intelligence
-- Dataset: Tourism Investment
-- Purpose: Clean and load annual tourism investment data.
-- Existing Oracle procedure: PR_CLEAN_TOURISM_INVESTMENT

SET SERVEROUTPUT ON;

CREATE OR REPLACE

PROCEDURE PR_CLEAN_TOURISM_INVESTMENT
AS
    CURSOR C_SOURCE IS
        SELECT
            ROWIDTOCHAR(S.ROWID) AS SOURCE_ROW_ID,
            S.ANNEE,
            S.INVESTMENT_REGISTRATION_USD,
            S.JOBS_TO_CREATE
        FROM STG_TOURISM_INVESTMENT S
        ORDER BY S.ROWID;

    L_LOG_ID          NUMBER;
    L_TOTAL           NUMBER := 0;
    L_LOADED          NUMBER := 0;
    L_REJECTED        NUMBER := 0;

    L_YEAR            NUMBER;
    L_YEAR_ID         NUMBER;
    L_INVESTMENT      NUMBER;
    L_JOBS            NUMBER;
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
        'TOURISM_INVESTMENT',
        0,
        0,
        0,
        'RUNNING',
        'Cleaning annual tourism investment data'
    )
    RETURNING LOG_ID INTO L_LOG_ID;

    FOR R IN C_SOURCE LOOP

        L_TOTAL := L_TOTAL + 1;
        L_REASON := NULL;
        L_YEAR := NULL;
        L_YEAR_ID := NULL;
        L_INVESTMENT := NULL;
        L_JOBS := NULL;

        -- 1. Validate and convert the year.
        IF TRIM(R.ANNEE) IS NULL THEN
            L_REASON := 'Missing investment year';
        ELSE
            BEGIN
                L_YEAR := TO_NUMBER(TRIM(R.ANNEE));

                IF L_YEAR <> TRUNC(L_YEAR) THEN
                    L_REASON := 'Investment year must be a whole number';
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
                    L_REASON := 'Invalid investment year: ' || SQLERRM;
            END;
        END IF;

        -- 2. Convert investment amount.
        -- A missing amount is allowed and remains NULL.
        IF L_REASON IS NULL
           AND TRIM(R.INVESTMENT_REGISTRATION_USD) IS NOT NULL
        THEN
            BEGIN
                L_INVESTMENT :=
                    TO_NUMBER(TRIM(R.INVESTMENT_REGISTRATION_USD));

                IF L_INVESTMENT < 0 THEN
                    L_REASON := 'Negative tourism investment amount';
                END IF;

            EXCEPTION
                WHEN OTHERS THEN
                    L_REASON := 'Tourism investment amount is not numeric';
            END;
        END IF;

        -- 3. Convert jobs count.
        -- The known text value is normalized to 48000.
        IF L_REASON IS NULL
           AND TRIM(R.JOBS_TO_CREATE) IS NOT NULL
        THEN
            BEGIN
                IF LOWER(TRIM(R.JOBS_TO_CREATE)) =
                   'forty-eight thousand'
                THEN
                    L_JOBS := 48000;
                ELSE
                    L_JOBS := TO_NUMBER(TRIM(R.JOBS_TO_CREATE));
                END IF;

                IF L_JOBS < 0 THEN
                    L_REASON := 'Negative jobs-to-create value';
                ELSIF L_JOBS <> TRUNC(L_JOBS) THEN
                    L_REASON := 'Jobs-to-create must be a whole number';
                END IF;

            EXCEPTION
                WHEN OTHERS THEN
                    L_REASON := 'Jobs-to-create value is not numeric';
            END;
        END IF;

        -- 4. Check for an existing investment year.
        IF L_REASON IS NULL THEN
            SELECT COUNT(*)
            INTO L_DUPLICATE_COUNT
            FROM TOURISM_INVESTMENT
            WHERE YEAR_ID = L_YEAR_ID;

            IF L_DUPLICATE_COUNT > 0 THEN
                L_REASON := 'Duplicate tourism investment year';
            END IF;
        END IF;

        -- 5. Insert valid records.
        IF L_REASON IS NULL THEN
            BEGIN
                INSERT INTO TOURISM_INVESTMENT (
                    YEAR_ID,
                    INVESTMENT_REGISTRATION_USD,
                    JOBS_TO_CREATE
                )
                VALUES (
                    L_YEAR_ID,
                    L_INVESTMENT,
                    L_JOBS
                );

                L_LOADED := L_LOADED + 1;

            EXCEPTION
                WHEN OTHERS THEN
                    L_ERROR_MESSAGE := SQLERRM;
                    L_REASON := 'Insert failed: ' || L_ERROR_MESSAGE;
            END;
        END IF;

        -- 6. Preserve rejected source records.
        IF L_REASON IS NOT NULL THEN

            INSERT INTO VR_DATA_REJECTIONS (
                DATASET_NAME,
                SOURCE_ROW_ID,
                REJECTION_REASON,
                REJECTED_DATA,
                LOG_ID
            )
            VALUES (
                'TOURISM_INVESTMENT',
                R.SOURCE_ROW_ID,
                L_REASON,
                TO_CLOB(
                    'ANNEE=' || NVL(R.ANNEE, 'NULL') ||
                    '; INVESTMENT_REGISTRATION_USD=' ||
                    NVL(R.INVESTMENT_REGISTRATION_USD, 'NULL') ||
                    '; JOBS_TO_CREATE=' ||
                    NVL(R.JOBS_TO_CREATE, 'NULL')
                ),
                L_LOG_ID
            );

            L_REJECTED := L_REJECTED + 1;

        END IF;

    END LOOP;

    -- 7. Finalize the load log.
    UPDATE VR_DATA_LOAD_LOG
    SET TOTAL_RECORDS = L_TOTAL,
        LOADED_RECORDS = L_LOADED,
        REJECTED_RECORDS = L_REJECTED,
        LOAD_STATUS = 'COMPLETED',
        REMARKS = 'Tourism investment cleaning completed'
    WHERE LOG_ID = L_LOG_ID;

    COMMIT;

    DBMS_OUTPUT.PUT_LINE('TOURISM INVESTMENT CLEANING COMPLETED');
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