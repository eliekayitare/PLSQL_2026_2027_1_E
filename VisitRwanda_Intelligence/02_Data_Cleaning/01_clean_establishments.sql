-- VisitRwanda Intelligence
-- Dataset: Establishments
-- Purpose: Clean and load establishment records from staging.
-- Existing Oracle procedure: PR_LOAD_ESTABLISHMENTS
-- Uses BULK COLLECT, FORALL and rejection logging.

SET SERVEROUTPUT ON;

CREATE OR REPLACE 

PROCEDURE PR_LOAD_ESTABLISHMENTS
IS
    CURSOR C_ROWS IS
        SELECT
            TO_NUMBER(TRIM(STAGING_ROW_ID)) AS STAGING_ROW_ID,
            TO_NUMBER(TRIM(PROVINCE_CODE)) AS PROVINCE_CODE,
            TO_NUMBER(TRIM(DISTRICT_CODE)) AS DISTRICT_CODE,
            TO_NUMBER(TRIM(VILLAGE_TYPE_CODE)) AS VILLAGE_TYPE_CODE,
            TO_NUMBER(TRIM(WORKING_PLACE_CODE)) AS WORKING_PLACE_CODE,
            TO_NUMBER(TRIM(WORKING_STATUS_CODE)) AS WORKING_STATUS_CODE,
            TO_NUMBER(TRIM(MANAGER_SEX_CODE)) AS MANAGER_SEX_CODE,
            TO_NUMBER(TRIM(MANAGER_AGE)) AS MANAGER_AGE,
            TO_NUMBER(TRIM(INSTITUTIONAL_SECTOR_CODE)) AS INSTITUTIONAL_SECTOR_CODE,
            TO_NUMBER(TRIM(OWNER_NATIONALITY_CODE)) AS OWNER_NATIONALITY_CODE,
            TO_NUMBER(TRIM(LEGAL_STATUS_CODE)) AS LEGAL_STATUS_CODE,
            TO_NUMBER(TRIM(OWNER_SEX_CODE)) AS OWNER_SEX_CODE,
            TO_NUMBER(TRIM(OWNER_AGE)) AS OWNER_AGE,
            TO_NUMBER(TRIM(ESTABLISHMENT_TYPE_CODE)) AS ESTABLISHMENT_TYPE_CODE,
            TO_NUMBER(TRIM(RWANDAN_MALE_STAFF)) AS RWANDAN_MALE_STAFF,
            TO_NUMBER(TRIM(RWANDAN_FEMALE_STAFF)) AS RWANDAN_FEMALE_STAFF,
            TO_NUMBER(TRIM(RWANDAN_TOTAL_STAFF)) AS RWANDAN_TOTAL_STAFF,
            TO_NUMBER(TRIM(FOREIGN_MALE_STAFF)) AS FOREIGN_MALE_STAFF,
            TO_NUMBER(TRIM(FOREIGN_FEMALE_STAFF)) AS FOREIGN_FEMALE_STAFF,
            TO_NUMBER(TRIM(FOREIGN_TOTAL_STAFF)) AS FOREIGN_TOTAL_STAFF,
            TO_NUMBER(TRIM(TOTAL_MALE_STAFF)) AS TOTAL_MALE_STAFF,
            TO_NUMBER(TRIM(TOTAL_FEMALE_STAFF)) AS TOTAL_FEMALE_STAFF,

            CASE
                WHEN TO_NUMBER(TRIM(TOTAL_STAFF)) = -1
                THEN TO_NUMBER(TRIM(TOTAL_MALE_STAFF))
                   + TO_NUMBER(TRIM(TOTAL_FEMALE_STAFF))
                ELSE TO_NUMBER(TRIM(TOTAL_STAFF))
            END AS TOTAL_STAFF,

            TO_NUMBER(TRIM(ANNUAL_TURNOVER_CATEGORY_2022))
                AS ANNUAL_TURNOVER_CATEGORY_2022,
            TO_NUMBER(TRIM(EMPLOYED_CAPITAL_CATEGORY))
                AS EMPLOYED_CAPITAL_CATEGORY,
            TO_NUMBER(TRIM(REGISTERED_SECTOR_FLAG))
                AS REGISTERED_SECTOR_FLAG,
            TO_NUMBER(TRIM(RSSB_REGISTRATION_FLAG))
                AS RSSB_REGISTRATION_FLAG,
            TO_NUMBER(TRIM(RDB_REGISTRATION_FLAG))
                AS RDB_REGISTRATION_FLAG,
            TO_NUMBER(TRIM(RRA_REGISTRATION_FLAG))
                AS RRA_REGISTRATION_FLAG,
            TO_NUMBER(TRIM(FOREIGN_GOODS_TRANSACTIONS_FLAG))
                AS FOREIGN_GOODS_TRANSACTIONS_FLAG,
            TO_NUMBER(TRIM(FOREIGN_SERVICES_TRANSACTIONS_FLAG))
                AS FOREIGN_SERVICES_TRANSACTIONS_FLAG,
            TO_NUMBER(TRIM(VAT_FLAG)) AS VAT_FLAG,
            TO_NUMBER(TRIM(PAYEE_TAX_FLAG)) AS PAYEE_TAX_FLAG,
            TO_NUMBER(TRIM(INCOME_TAX_FLAG)) AS INCOME_TAX_FLAG,
            TO_NUMBER(TRIM(TRADING_LICENSE_TAX_FLAG))
                AS TRADING_LICENSE_TAX_FLAG,
            TO_NUMBER(TRIM(HAS_TIN_FLAG)) AS HAS_TIN_FLAG,
            TO_NUMBER(TRIM(ISIC_MAJOR_ACTIVITY_CODE))
                AS ISIC_MAJOR_ACTIVITY_CODE,
            TO_NUMBER(TRIM(ESTABLISHMENT_SIZE_CODE))
                AS ESTABLISHMENT_SIZE_CODE,
            TO_NUMBER(TRIM(FORMALITY_CODE)) AS FORMALITY_CODE,

            CASE
                WHEN TRIM(YEAR_STARTED_OPERATION) IS NULL
                    THEN NULL
                WHEN TO_NUMBER(TRIM(YEAR_STARTED_OPERATION)) = 1800
                    THEN NULL
                WHEN TO_NUMBER(TRIM(YEAR_STARTED_OPERATION)) > 2026
                    THEN NULL
                ELSE TO_NUMBER(TRIM(YEAR_STARTED_OPERATION))
            END AS YEAR_STARTED_OPERATION,

            TO_NUMBER(TRIM(START_YEAR_GROUP_CODE))
                AS START_YEAR_GROUP_CODE

        FROM STG_ESTABLISHMENT
        ORDER BY TO_NUMBER(TRIM(STAGING_ROW_ID));

    TYPE T_ROWS IS TABLE OF C_ROWS%ROWTYPE
        INDEX BY PLS_INTEGER;

    L_ROWS T_ROWS;

    L_LOG_ID NUMBER;
    L_TOTAL NUMBER;
    L_LOADED NUMBER := 0;
    L_REJECTED NUMBER := 0;

    L_ERROR_MESSAGE VARCHAR2(1000);
    L_ERROR_INDEX PLS_INTEGER;
    L_REJECTED_STAGING_ID NUMBER;

    E_BULK_ERRORS EXCEPTION;
    PRAGMA EXCEPTION_INIT(E_BULK_ERRORS, -24381);

BEGIN
    SELECT COUNT(*)
    INTO L_TOTAL
    FROM STG_ESTABLISHMENT;

    IF L_TOTAL = 0 THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'No establishment staging records found.'
        );
    END IF;

    -- Create the log with zero counts to satisfy its check constraint.
    INSERT INTO VR_DATA_LOAD_LOG (
        DATASET_NAME,
        TOTAL_RECORDS,
        LOADED_RECORDS,
        REJECTED_RECORDS,
        LOAD_STATUS,
        REMARKS
    )
    VALUES (
        'STG_ESTABLISHMENT',
        0,
        0,
        0,
        'PROCESSING',
        'Establishment data cleaning and loading'
    )
    RETURNING LOG_ID INTO L_LOG_ID;

    OPEN C_ROWS;

    LOOP
        FETCH C_ROWS
        BULK COLLECT INTO L_ROWS
        LIMIT 500;

        EXIT WHEN L_ROWS.COUNT = 0;

        BEGIN

            FORALL I IN 1..L_ROWS.COUNT SAVE EXCEPTIONS

                INSERT INTO ESTABLISHMENT (
                    STAGING_ROW_ID,
                    PROVINCE_CODE,
                    DISTRICT_CODE,
                    VILLAGE_TYPE_CODE,
                    WORKING_PLACE_CODE,
                    WORKING_STATUS_CODE,
                    MANAGER_SEX_CODE,
                    MANAGER_AGE,
                    INSTITUTIONAL_SECTOR_CODE,
                    OWNER_NATIONALITY_CODE,
                    LEGAL_STATUS_CODE,
                    OWNER_SEX_CODE,
                    OWNER_AGE,
                    ESTABLISHMENT_TYPE_CODE,
                    RWANDAN_MALE_STAFF,
                    RWANDAN_FEMALE_STAFF,
                    RWANDAN_TOTAL_STAFF,
                    FOREIGN_MALE_STAFF,
                    FOREIGN_FEMALE_STAFF,
                    FOREIGN_TOTAL_STAFF,
                    TOTAL_MALE_STAFF,
                    TOTAL_FEMALE_STAFF,
                    TOTAL_STAFF,
                    ANNUAL_TURNOVER_CATEGORY_2022,
                    EMPLOYED_CAPITAL_CATEGORY,
                    REGISTERED_SECTOR_FLAG,
                    RSSB_REGISTRATION_FLAG,
                    RDB_REGISTRATION_FLAG,
                    RRA_REGISTRATION_FLAG,
                    FOREIGN_GOODS_TRANSACTIONS_FLAG,
                    FOREIGN_SERVICES_TRANSACTIONS_FLAG,
                    VAT_FLAG,
                    PAYEE_TAX_FLAG,
                    INCOME_TAX_FLAG,
                    TRADING_LICENSE_TAX_FLAG,
                    HAS_TIN_FLAG,
                    ISIC_MAJOR_ACTIVITY_CODE,
                    ESTABLISHMENT_SIZE_CODE,
                    FORMALITY_CODE,
                    YEAR_STARTED_OPERATION,
                    START_YEAR_GROUP_CODE
                )
                VALUES (
                    L_ROWS(I).STAGING_ROW_ID,
                    L_ROWS(I).PROVINCE_CODE,
                    L_ROWS(I).DISTRICT_CODE,
                    L_ROWS(I).VILLAGE_TYPE_CODE,
                    L_ROWS(I).WORKING_PLACE_CODE,
                    L_ROWS(I).WORKING_STATUS_CODE,
                    L_ROWS(I).MANAGER_SEX_CODE,
                    L_ROWS(I).MANAGER_AGE,
                    L_ROWS(I).INSTITUTIONAL_SECTOR_CODE,
                    L_ROWS(I).OWNER_NATIONALITY_CODE,
                    L_ROWS(I).LEGAL_STATUS_CODE,
                    L_ROWS(I).OWNER_SEX_CODE,
                    L_ROWS(I).OWNER_AGE,
                    L_ROWS(I).ESTABLISHMENT_TYPE_CODE,
                    L_ROWS(I).RWANDAN_MALE_STAFF,
                    L_ROWS(I).RWANDAN_FEMALE_STAFF,
                    L_ROWS(I).RWANDAN_TOTAL_STAFF,
                    L_ROWS(I).FOREIGN_MALE_STAFF,
                    L_ROWS(I).FOREIGN_FEMALE_STAFF,
                    L_ROWS(I).FOREIGN_TOTAL_STAFF,
                    L_ROWS(I).TOTAL_MALE_STAFF,
                    L_ROWS(I).TOTAL_FEMALE_STAFF,
                    L_ROWS(I).TOTAL_STAFF,
                    L_ROWS(I).ANNUAL_TURNOVER_CATEGORY_2022,
                    L_ROWS(I).EMPLOYED_CAPITAL_CATEGORY,
                    L_ROWS(I).REGISTERED_SECTOR_FLAG,
                    L_ROWS(I).RSSB_REGISTRATION_FLAG,
                    L_ROWS(I).RDB_REGISTRATION_FLAG,
                    L_ROWS(I).RRA_REGISTRATION_FLAG,
                    L_ROWS(I).FOREIGN_GOODS_TRANSACTIONS_FLAG,
                    L_ROWS(I).FOREIGN_SERVICES_TRANSACTIONS_FLAG,
                    L_ROWS(I).VAT_FLAG,
                    L_ROWS(I).PAYEE_TAX_FLAG,
                    L_ROWS(I).INCOME_TAX_FLAG,
                    L_ROWS(I).TRADING_LICENSE_TAX_FLAG,
                    L_ROWS(I).HAS_TIN_FLAG,
                    L_ROWS(I).ISIC_MAJOR_ACTIVITY_CODE,
                    L_ROWS(I).ESTABLISHMENT_SIZE_CODE,
                    L_ROWS(I).FORMALITY_CODE,
                    L_ROWS(I).YEAR_STARTED_OPERATION,
                    L_ROWS(I).START_YEAR_GROUP_CODE
                );

            L_LOADED := L_LOADED + L_ROWS.COUNT;

        EXCEPTION
            WHEN E_BULK_ERRORS THEN

                L_LOADED := L_LOADED
                    + L_ROWS.COUNT
                    - SQL%BULK_EXCEPTIONS.COUNT;

                L_REJECTED := L_REJECTED
                    + SQL%BULK_EXCEPTIONS.COUNT;

                FOR J IN 1..SQL%BULK_EXCEPTIONS.COUNT LOOP

                    L_ERROR_INDEX :=
                        SQL%BULK_EXCEPTIONS(J).ERROR_INDEX;

                    L_REJECTED_STAGING_ID :=
                        L_ROWS(L_ERROR_INDEX).STAGING_ROW_ID;

                    L_ERROR_MESSAGE :=
                        SQLERRM(
                            -SQL%BULK_EXCEPTIONS(J).ERROR_CODE
                        );

                    INSERT INTO VR_DATA_REJECTIONS (
                        DATASET_NAME,
                        SOURCE_ROW_ID,
                        REJECTION_REASON,
                        REJECTED_DATA,
                        LOG_ID
                    )
                    VALUES (
                        'STG_ESTABLISHMENT',
                        TO_CHAR(L_REJECTED_STAGING_ID),
                        SUBSTR(L_ERROR_MESSAGE, 1, 1000),
                        'Original row preserved in STG_ESTABLISHMENT. '
                            || 'STAGING_ROW_ID='
                            || TO_CHAR(L_REJECTED_STAGING_ID),
                        L_LOG_ID
                    );

                END LOOP;

        END;
    END LOOP;

    CLOSE C_ROWS;

    -- Update all counts together to satisfy the check constraint.
    UPDATE VR_DATA_LOAD_LOG
    SET TOTAL_RECORDS = L_TOTAL,
        LOADED_RECORDS = L_LOADED,
        REJECTED_RECORDS = L_REJECTED,
        LOAD_STATUS =
            CASE
                WHEN L_REJECTED = 0 THEN 'COMPLETED'
                ELSE 'COMPLETED_WITH_REJECTIONS'
            END,
        REMARKS =
            'Establishment cleaning and loading completed.'
    WHERE LOG_ID = L_LOG_ID;

    COMMIT;

    DBMS_OUTPUT.PUT_LINE('ESTABLISHMENT LOADING SUMMARY');
    DBMS_OUTPUT.PUT_LINE('Total records: ' || L_TOTAL);
    DBMS_OUTPUT.PUT_LINE('Loaded records: ' || L_LOADED);
    DBMS_OUTPUT.PUT_LINE('Rejected records: ' || L_REJECTED);

EXCEPTION
    WHEN OTHERS THEN

        IF C_ROWS%ISOPEN THEN
            CLOSE C_ROWS;
        END IF;

        ROLLBACK;

        RAISE;

END;
/
