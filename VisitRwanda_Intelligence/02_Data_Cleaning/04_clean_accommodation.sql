-- VisitRwanda Intelligence
-- Dataset: Accommodation Capacity
-- Purpose: Clean and load district-level accommodation data.
-- Existing Oracle procedure: PR_CLEAN_ACCOMMODATION_CAPACITY

SET SERVEROUTPUT ON;

CREATE OR REPLACE

PROCEDURE PR_CLEAN_ACCOMMODATION_CAPACITY
AS
    CURSOR C_SOURCE IS
        SELECT
            ROWIDTOCHAR(S.ROWID) AS SOURCE_ROW_ID,
            S.AREA,
            S.CATEGORY,
            S.YEAR,
            S.VALUE
        FROM STG_ACCOMMODATION_DISTRICT S
        ORDER BY S.ROWID;

    L_LOG_ID          NUMBER;
    L_TOTAL           NUMBER := 0;
    L_LOADED          NUMBER := 0;
    L_REJECTED        NUMBER := 0;

    L_DISTRICT_CODE   NUMBER;
    L_YEAR_ID         NUMBER;
    L_YEAR            NUMBER;
    L_VALUE           NUMBER;
    L_CATEGORY        VARCHAR2(100);
    L_REASON          VARCHAR2(1000);

    L_DUPLICATE_COUNT NUMBER;
    L_ERROR_MESSAGE   VARCHAR2(1000);

BEGIN
    -- Create the load log first.
    INSERT INTO VR_DATA_LOAD_LOG (
        DATASET_NAME,
        TOTAL_RECORDS,
        LOADED_RECORDS,
        REJECTED_RECORDS,
        LOAD_STATUS,
        REMARKS
    )
    VALUES (
        'ACCOMMODATION_CAPACITY',
        0,
        0,
        0,
        'RUNNING',
        'Cleaning district-level accommodation capacity data'
    )
    RETURNING LOG_ID INTO L_LOG_ID;

    FOR R IN C_SOURCE LOOP

        L_TOTAL := L_TOTAL + 1;
        L_REASON := NULL;
        L_DISTRICT_CODE := NULL;
        L_YEAR_ID := NULL;
        L_YEAR := NULL;
        L_VALUE := NULL;
        L_CATEGORY := NULL;

        -- 1. Reject national aggregate rows.
        IF UPPER(TRIM(R.AREA)) = 'RWANDA (TOTAL)'
           OR UPPER(TRIM(R.CATEGORY)) LIKE 'TOTAL%'
        THEN
            L_REASON :=
                'National aggregate record; destination stores district-level data only';

        -- 2. Check required source fields.
        ELSIF TRIM(R.AREA) IS NULL
           OR TRIM(R.CATEGORY) IS NULL
           OR TRIM(R.YEAR) IS NULL
        THEN
            L_REASON := 'Missing district, category, or year';

        -- 3. Validate the category.
        ELSIF UPPER(TRIM(R.CATEGORY)) = 'NUMBER OF ROOMS' THEN
            L_CATEGORY := 'Number of Rooms';

        ELSIF UPPER(TRIM(R.CATEGORY)) = 'NUMBER OF ACCOMMODATIONS' THEN
            L_CATEGORY := 'Number of accommodations';

        ELSE
            L_REASON := 'Unrecognized accommodation category';
        END IF;

        -- 4. Validate and convert the year.
        IF L_REASON IS NULL THEN
            BEGIN
                L_YEAR := TO_NUMBER(TRIM(R.YEAR));

                SELECT YEAR_ID
                INTO L_YEAR_ID
                FROM YEAR_DIMENSION
                WHERE YEAR_ID = L_YEAR;

            EXCEPTION
                WHEN VALUE_ERROR THEN
                    L_REASON := 'Year is not numeric';

                WHEN INVALID_NUMBER THEN
                    L_REASON := 'Year is not numeric';

                WHEN NO_DATA_FOUND THEN
                    L_REASON := 'Year does not exist in YEAR_DIMENSION';

                WHEN TOO_MANY_ROWS THEN
                    L_REASON := 'Duplicate year in YEAR_DIMENSION';
            END;
        END IF;

        -- 5. Validate and convert the capacity value.
        IF L_REASON IS NULL THEN
            IF TRIM(R.VALUE) IS NULL THEN
                L_REASON := 'Missing accommodation capacity value';
            ELSE
                BEGIN
                    L_VALUE := TO_NUMBER(TRIM(R.VALUE));

                    IF L_VALUE < 0 THEN
                        L_REASON := 'Negative accommodation capacity value';
                    END IF;

                EXCEPTION
                    WHEN OTHERS THEN
                        L_REASON := 'Accommodation capacity value is not numeric';
                END;
            END IF;
        END IF;

        -- 6. Find the matching district code.
        IF L_REASON IS NULL THEN
            BEGIN
                SELECT DISTRICT_CODE
                INTO L_DISTRICT_CODE
                FROM DISTRICT
                WHERE UPPER(TRIM(DISTRICT_NAME)) =
                      UPPER(TRIM(R.AREA));

            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    L_REASON := 'District name not found in DISTRICT table';

                WHEN TOO_MANY_ROWS THEN
                    L_REASON := 'District name matches multiple district records';
            END;
        END IF;

        -- 7. Check for an existing district/year/category record.
        IF L_REASON IS NULL THEN
            SELECT COUNT(*)
            INTO L_DUPLICATE_COUNT
            FROM ACCOMMODATION_CAPACITY
            WHERE DISTRICT_CODE = L_DISTRICT_CODE
              AND YEAR_ID = L_YEAR_ID
              AND CATEGORY = L_CATEGORY;

            IF L_DUPLICATE_COUNT > 0 THEN
                L_REASON := 'Duplicate district, year, and category record';
            END IF;
        END IF;

        -- 8. Insert valid records.
        IF L_REASON IS NULL THEN
            BEGIN
                INSERT INTO ACCOMMODATION_CAPACITY (
                    DISTRICT_CODE,
                    YEAR_ID,
                    CATEGORY,
                    VALUE
                )
                VALUES (
                    L_DISTRICT_CODE,
                    L_YEAR_ID,
                    L_CATEGORY,
                    L_VALUE
                );

                L_LOADED := L_LOADED + 1;

            EXCEPTION
                WHEN OTHERS THEN
                    L_ERROR_MESSAGE := SQLERRM;
                    L_REASON := 'Insert failed: ' || L_ERROR_MESSAGE;
            END;
        END IF;

        -- 9. Preserve rejected source records.
        IF L_REASON IS NOT NULL THEN

            INSERT INTO VR_DATA_REJECTIONS (
                DATASET_NAME,
                SOURCE_ROW_ID,
                REJECTION_REASON,
                REJECTED_DATA,
                LOG_ID
            )
            VALUES (
                'ACCOMMODATION_CAPACITY',
                R.SOURCE_ROW_ID,
                L_REASON,
                TO_CLOB(
                    'AREA=' || NVL(R.AREA, 'NULL') ||
                    '; CATEGORY=' || NVL(R.CATEGORY, 'NULL') ||
                    '; YEAR=' || NVL(R.YEAR, 'NULL') ||
                    '; VALUE=' || NVL(R.VALUE, 'NULL')
                ),
                L_LOG_ID
            );

            L_REJECTED := L_REJECTED + 1;

        END IF;

    END LOOP;

    -- 10. Finalize the load log.
    UPDATE VR_DATA_LOAD_LOG
    SET TOTAL_RECORDS = L_TOTAL,
        LOADED_RECORDS = L_LOADED,
        REJECTED_RECORDS = L_REJECTED,
        LOAD_STATUS = 'COMPLETED',
        REMARKS = 'District-level accommodation capacity cleaning completed'
    WHERE LOG_ID = L_LOG_ID;

    COMMIT;

    DBMS_OUTPUT.PUT_LINE('ACCOMMODATION CAPACITY CLEANING COMPLETED');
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