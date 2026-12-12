
SET SERVEROUTPUT ON;

PROMPT ==========================================
PROMPT SKILLMATCH RWANDA - ETL PACKAGE
PROMPT ==========================================

--------------------------------------------------
-- 1. PACKAGE SPECIFICATION
--------------------------------------------------

CREATE OR REPLACE PACKAGE SM_ETL_PKG AS

    PROCEDURE EXTRACT_TO_STAGING(
        P_BATCH_ID OUT NUMBER
    );

    PROCEDURE VALIDATE_AND_LOAD(
        P_BATCH_ID IN NUMBER
    );

    PROCEDURE RUN_ETL;

    PROCEDURE SHOW_LOAD_SUMMARY(
        P_BATCH_ID IN NUMBER
    );

END SM_ETL_PKG;
/

SHOW ERRORS PACKAGE SM_ETL_PKG;


--------------------------------------------------
-- 2. PACKAGE BODY
--------------------------------------------------

CREATE OR REPLACE PACKAGE BODY SM_ETL_PKG AS


    --------------------------------------------------
    -- 2.1 EXTRACT RAW DATA INTO STAGING
    --------------------------------------------------

    PROCEDURE EXTRACT_TO_STAGING(
        P_BATCH_ID OUT NUMBER
    )
    IS
        V_TOTAL_ROWS NUMBER;
        V_PREVIOUS_LOAD NUMBER;

    BEGIN

        -- Prevent loading the same completed dataset twice

        SELECT COUNT(*)
        INTO V_PREVIOUS_LOAD
        FROM SM_DATA_LOAD_LOG
        WHERE DATASET_NAME = 'NISR Rwanda LFS 2024'
          AND LOAD_STATUS = 'COMPLETED';

        IF V_PREVIOUS_LOAD > 0 THEN
            RAISE_APPLICATION_ERROR(
                -20051,
                'The NISR 2024 dataset has already been loaded successfully.'
            );
        END IF;


        -- Create a new batch record

        INSERT INTO SM_DATA_LOAD_LOG (
            DATASET_NAME,
            SOURCE_FILE,
            STARTED_AT,
            LOAD_STATUS,
            LOAD_MESSAGE
        )
        VALUES (
            'NISR Rwanda LFS 2024',
            'NISR_LFS_2024.csv',
            SYSTIMESTAMP,
            'STARTED',
            'Raw data extraction started.'
        )
        RETURNING LOAD_ID INTO P_BATCH_ID;


        -- Copy original data into staging

        INSERT INTO SM_NISR_STAGING (
            SOURCE_ROW_NUMBER,
            BATCH_ID,
            SURVEY_YEAR,
            AGE_RAW,
            SEX_RAW,
            EDUCATION_RAW,
            TECHNICAL_TRAINING_RAW,
            EMPLOYMENT_STATUS_RAW,
            SEEKING_WORK_RAW,
            UNEMPLOYMENT_DURATION_RAW,
            DISTRICT_RAW,
            PROVINCE_RAW,
            OCCUPATION_CODE_RAW,
            SURVEY_WEIGHT_RAW
        )
        SELECT
            RAW_ROW_ID,
            P_BATCH_ID,
            LFS_YEAR,
            A04,
            A01,
            B02A,
            B10,
            STATUS1,
            C19,
            UD,
            CODE_DIS,
            PROVINCE,
            ISCO2DIGIT,
            WEIGHT2
        FROM SM_NISR_RAW;

        V_TOTAL_ROWS := SQL%ROWCOUNT;


        UPDATE SM_DATA_LOAD_LOG
        SET TOTAL_ROWS = V_TOTAL_ROWS,
            LOAD_MESSAGE = 'Raw data successfully extracted into staging.'
        WHERE LOAD_ID = P_BATCH_ID;

        COMMIT;


        DBMS_OUTPUT.PUT_LINE(
            'Extraction completed. Batch ID: ' || P_BATCH_ID
        );

        DBMS_OUTPUT.PUT_LINE(
            'Rows extracted into staging: ' || V_TOTAL_ROWS
        );


    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;

    END EXTRACT_TO_STAGING;



    --------------------------------------------------
    -- 2.2 VALIDATE, TRANSFORM AND LOAD DATA
    --     USING BULK COLLECT AND FORALL
    --------------------------------------------------

    PROCEDURE VALIDATE_AND_LOAD(
        P_BATCH_ID IN NUMBER
    )
    IS

        V_STATUS VARCHAR2(20);
        V_TOTAL NUMBER;
        V_LOADED NUMBER := 0;
        V_REJECTED NUMBER := 0;
        V_ERROR_MESSAGE VARCHAR2(1000);


        --------------------------------------------------
        -- COLLECTION TYPES FOR BULK PROCESSING
        --------------------------------------------------

        TYPE T_NUM_TAB IS TABLE OF NUMBER
            INDEX BY PLS_INTEGER;

        TYPE T_SEX_TAB IS TABLE OF VARCHAR2(20)
            INDEX BY PLS_INTEGER;

        TYPE T_EDU_TAB IS TABLE OF VARCHAR2(100)
            INDEX BY PLS_INTEGER;

        TYPE T_STATUS_TAB IS TABLE OF VARCHAR2(50)
            INDEX BY PLS_INTEGER;

        TYPE T_OCC_TAB IS TABLE OF VARCHAR2(30)
            INDEX BY PLS_INTEGER;


        --------------------------------------------------
        -- COLLECTION VARIABLES
        --------------------------------------------------

        L_SOURCE_ROW T_NUM_TAB;
        L_YEAR T_NUM_TAB;
        L_AGE T_NUM_TAB;
        L_SEX T_SEX_TAB;
        L_EDUCATION T_EDU_TAB;
        L_TRAINING T_EDU_TAB;
        L_STATUS T_STATUS_TAB;
        L_DURATION T_STATUS_TAB;
        L_DISTRICT T_EDU_TAB;
        L_PROVINCE T_EDU_TAB;
        L_OCCUPATION T_OCC_TAB;
        L_WEIGHT T_NUM_TAB;


        --------------------------------------------------
        -- CURSOR FOR VALID RECORDS
        --------------------------------------------------

        CURSOR C_VALID_ROWS IS

            WITH PARSED_DATA AS (
                SELECT
                    SOURCE_ROW_NUMBER,

                    CASE
                        WHEN TRIM(SURVEY_YEAR) IS NOT NULL
                         AND VALIDATE_CONVERSION(
                             TRIM(SURVEY_YEAR) AS NUMBER
                         ) = 1
                        THEN TO_NUMBER(TRIM(SURVEY_YEAR))
                    END AS YEAR_NUM,

                    CASE
                        WHEN TRIM(AGE_RAW) IS NOT NULL
                         AND VALIDATE_CONVERSION(
                             TRIM(AGE_RAW) AS NUMBER
                         ) = 1
                        THEN TO_NUMBER(TRIM(AGE_RAW))
                    END AS AGE_NUM,

                    TRIM(SEX_RAW) AS SEX_VALUE,

                    EDUCATION_RAW,
                    TECHNICAL_TRAINING_RAW,

                    TRIM(EMPLOYMENT_STATUS_RAW) AS STATUS_VALUE,

                    UNEMPLOYMENT_DURATION_RAW,
                    DISTRICT_RAW,
                    PROVINCE_RAW,
                    OCCUPATION_CODE_RAW,

                    CASE
                        WHEN TRIM(SURVEY_WEIGHT_RAW) IS NOT NULL
                         AND VALIDATE_CONVERSION(
                             TRIM(SURVEY_WEIGHT_RAW) AS NUMBER
                         ) = 1
                        THEN TO_NUMBER(TRIM(SURVEY_WEIGHT_RAW))
                    END AS WEIGHT_NUM

                FROM SM_NISR_STAGING
                WHERE BATCH_ID = P_BATCH_ID
            )

            SELECT
                SOURCE_ROW_NUMBER,
                YEAR_NUM,
                AGE_NUM,
                SEX_VALUE,
                EDUCATION_RAW,
                TECHNICAL_TRAINING_RAW,
                STATUS_VALUE,
                UNEMPLOYMENT_DURATION_RAW,
                DISTRICT_RAW,
                PROVINCE_RAW,
                OCCUPATION_CODE_RAW,
                WEIGHT_NUM

            FROM PARSED_DATA

            WHERE YEAR_NUM = 2024
              AND AGE_NUM BETWEEN 0 AND 110
              AND SEX_VALUE IN ('1', '2')
              AND (
                    STATUS_VALUE IS NULL
                    OR STATUS_VALUE IN ('1.0', '2.0', '3.0')
                  )
              AND WEIGHT_NUM >= 0;


    BEGIN

        --------------------------------------------------
        -- CONFIRM THE BATCH EXISTS AND IS READY
        --------------------------------------------------

        SELECT LOAD_STATUS, TOTAL_ROWS
        INTO V_STATUS, V_TOTAL
        FROM SM_DATA_LOAD_LOG
        WHERE LOAD_ID = P_BATCH_ID
        FOR UPDATE;


        IF V_STATUS <> 'STARTED' THEN
            RAISE_APPLICATION_ERROR(
                -20052,
                'This batch is not in STARTED status.'
            );
        END IF;


        --------------------------------------------------
        -- PREVENT PROCESSING A BATCH MORE THAN ONCE
        --------------------------------------------------

        SELECT COUNT(*)
        INTO V_LOADED
        FROM SM_LFS_RECORDS
        WHERE BATCH_ID = P_BATCH_ID;


        IF V_LOADED > 0 THEN
            RAISE_APPLICATION_ERROR(
                -20053,
                'This batch has already been processed.'
            );
        END IF;


        --------------------------------------------------
        -- 2A. LOAD VALID RECORDS
        --     USING BULK COLLECT AND FORALL
        --------------------------------------------------

        OPEN C_VALID_ROWS;

        LOOP

            FETCH C_VALID_ROWS BULK COLLECT INTO
                L_SOURCE_ROW,
                L_YEAR,
                L_AGE,
                L_SEX,
                L_EDUCATION,
                L_TRAINING,
                L_STATUS,
                L_DURATION,
                L_DISTRICT,
                L_PROVINCE,
                L_OCCUPATION,
                L_WEIGHT
            LIMIT 500;


            EXIT WHEN L_SOURCE_ROW.COUNT = 0;


            -- FORALL inserts multiple records efficiently

            FORALL I IN 1 .. L_SOURCE_ROW.COUNT

                INSERT INTO SM_LFS_RECORDS (
                    SOURCE_ROW_NUMBER,
                    BATCH_ID,
                    SURVEY_YEAR,
                    AGE,
                    SEX,
                    EDUCATION_LEVEL,
                    TECHNICAL_TRAINING,
                    EMPLOYMENT_STATUS,
                    SEEKING_WORK,
                    UNEMPLOYMENT_DURATION,
                    DISTRICT,
                    PROVINCE,
                    OCCUPATION_CODE,
                    SURVEY_WEIGHT,
                    LOADED_AT
                )

                VALUES (
                    L_SOURCE_ROW(I),
                    P_BATCH_ID,
                    L_YEAR(I),
                    L_AGE(I),
                    L_SEX(I),
                    L_EDUCATION(I),
                    L_TRAINING(I),
                    L_STATUS(I),
                    NULL,
                    L_DURATION(I),
                    L_DISTRICT(I),
                    L_PROVINCE(I),
                    L_OCCUPATION(I),
                    L_WEIGHT(I),
                    SYSTIMESTAMP
                );


            V_LOADED := V_LOADED + L_SOURCE_ROW.COUNT;

        END LOOP;

        CLOSE C_VALID_ROWS;



        --------------------------------------------------
        -- 2B. PRESERVE INVALID RECORDS WITH REASONS
        --------------------------------------------------

        INSERT INTO SM_NISR_REJECTED (
            SOURCE_ROW_NUMBER,
            BATCH_ID,
            REJECTION_REASON,
            RAW_RECORD,
            REJECTED_AT
        )

        SELECT
            SOURCE_ROW_NUMBER,
            BATCH_ID,

            CASE
                WHEN YEAR_NUM IS NULL OR YEAR_NUM <> 2024
                    THEN 'Invalid or missing survey year.'

                WHEN AGE_NUM IS NULL
                  OR AGE_NUM < 0
                  OR AGE_NUM > 110
                    THEN 'Invalid or missing age.'

                WHEN SEX_VALUE IS NULL
                  OR SEX_VALUE NOT IN ('1', '2')
                    THEN 'Invalid or missing sex code.'

                WHEN STATUS_VALUE IS NOT NULL
                 AND STATUS_VALUE NOT IN ('1.0', '2.0', '3.0')
                    THEN 'Unrecognized labour-force status code.'

                WHEN WEIGHT_NUM IS NULL OR WEIGHT_NUM < 0
                    THEN 'Invalid or missing survey weight.'

                ELSE 'Record failed validation.'
            END,


            SUBSTR(
                'SOURCE_ROW=' || SOURCE_ROW_NUMBER ||
                '; YEAR=' || NVL(TO_CHAR(YEAR_NUM), 'NULL') ||
                '; AGE=' || NVL(TO_CHAR(AGE_NUM), 'NULL') ||
                '; SEX=' || NVL(SEX_VALUE, 'NULL') ||
                '; EDUCATION=' || NVL(EDUCATION_RAW, 'NULL') ||
                '; STATUS=' || NVL(STATUS_VALUE, 'NULL') ||
                '; WEIGHT=' || NVL(TO_CHAR(WEIGHT_NUM), 'NULL'),
                1,
                4000
            ),

            SYSTIMESTAMP


        FROM (
            SELECT
                SOURCE_ROW_NUMBER,
                BATCH_ID,
                EDUCATION_RAW,

                TRIM(SEX_RAW) AS SEX_VALUE,

                TRIM(EMPLOYMENT_STATUS_RAW) AS STATUS_VALUE,

                CASE
                    WHEN TRIM(SURVEY_YEAR) IS NOT NULL
                     AND VALIDATE_CONVERSION(
                         TRIM(SURVEY_YEAR) AS NUMBER
                     ) = 1
                    THEN TO_NUMBER(TRIM(SURVEY_YEAR))
                END AS YEAR_NUM,

                CASE
                    WHEN TRIM(AGE_RAW) IS NOT NULL
                     AND VALIDATE_CONVERSION(
                         TRIM(AGE_RAW) AS NUMBER
                     ) = 1
                    THEN TO_NUMBER(TRIM(AGE_RAW))
                END AS AGE_NUM,

                CASE
                    WHEN TRIM(SURVEY_WEIGHT_RAW) IS NOT NULL
                     AND VALIDATE_CONVERSION(
                         TRIM(SURVEY_WEIGHT_RAW) AS NUMBER
                     ) = 1
                    THEN TO_NUMBER(TRIM(SURVEY_WEIGHT_RAW))
                END AS WEIGHT_NUM

            FROM SM_NISR_STAGING
            WHERE BATCH_ID = P_BATCH_ID
        )


        WHERE YEAR_NUM IS NULL
           OR YEAR_NUM <> 2024

           OR AGE_NUM IS NULL
           OR AGE_NUM < 0
           OR AGE_NUM > 110

           OR SEX_VALUE IS NULL
           OR SEX_VALUE NOT IN ('1', '2')

           OR (
                STATUS_VALUE IS NOT NULL
                AND STATUS_VALUE NOT IN ('1.0', '2.0', '3.0')
              )

           OR WEIGHT_NUM IS NULL
           OR WEIGHT_NUM < 0;


        V_REJECTED := SQL%ROWCOUNT;



        --------------------------------------------------
        -- 2C. UPDATE THE BATCH LOG
        --------------------------------------------------

        UPDATE SM_DATA_LOAD_LOG

        SET LOADED_ROWS = V_LOADED,
            REJECTED_ROWS = V_REJECTED,
            COMPLETED_AT = SYSTIMESTAMP,
            LOAD_STATUS = 'COMPLETED',

            LOAD_MESSAGE =
                'ETL completed successfully. Valid records loaded and invalid records preserved.'

        WHERE LOAD_ID = P_BATCH_ID;


        COMMIT;


        DBMS_OUTPUT.PUT_LINE(
            'Validation and loading completed.'
        );

        DBMS_OUTPUT.PUT_LINE(
            'Batch ID: ' || P_BATCH_ID
        );

        DBMS_OUTPUT.PUT_LINE(
            'Loaded records: ' || V_LOADED
        );

        DBMS_OUTPUT.PUT_LINE(
            'Rejected records: ' || V_REJECTED
        );


    EXCEPTION
        WHEN OTHERS THEN

            V_ERROR_MESSAGE := SUBSTR(SQLERRM, 1, 1000);

            ROLLBACK;

            UPDATE SM_DATA_LOAD_LOG
            SET LOAD_STATUS = 'FAILED',
                COMPLETED_AT = SYSTIMESTAMP,
                LOAD_MESSAGE = V_ERROR_MESSAGE
            WHERE LOAD_ID = P_BATCH_ID;

            COMMIT;

            RAISE;

    END VALIDATE_AND_LOAD;



    --------------------------------------------------
    -- 2.3 RUN THE COMPLETE ETL PROCESS
    --------------------------------------------------

    PROCEDURE RUN_ETL IS

        V_BATCH_ID NUMBER;

    BEGIN

        DBMS_OUTPUT.PUT_LINE(
            'Starting SkillMatch ETL process...'
        );

        EXTRACT_TO_STAGING(V_BATCH_ID);

        VALIDATE_AND_LOAD(V_BATCH_ID);

        SHOW_LOAD_SUMMARY(V_BATCH_ID);


    EXCEPTION
        WHEN OTHERS THEN

            DBMS_OUTPUT.PUT_LINE(
                'ETL process failed: ' || SQLERRM
            );

            RAISE;

    END RUN_ETL;



    --------------------------------------------------
    -- 2.4 DISPLAY THE ETL LOAD SUMMARY
    --------------------------------------------------

    PROCEDURE SHOW_LOAD_SUMMARY(
        P_BATCH_ID IN NUMBER
    )
    IS

        V_DATASET_NAME VARCHAR2(200);
        V_TOTAL NUMBER;
        V_LOADED NUMBER;
        V_REJECTED NUMBER;
        V_STATUS VARCHAR2(30);
        V_MESSAGE VARCHAR2(1000);

    BEGIN

        SELECT
            DATASET_NAME,
            TOTAL_ROWS,
            LOADED_ROWS,
            REJECTED_ROWS,
            LOAD_STATUS,
            LOAD_MESSAGE

        INTO
            V_DATASET_NAME,
            V_TOTAL,
            V_LOADED,
            V_REJECTED,
            V_STATUS,
            V_MESSAGE

        FROM SM_DATA_LOAD_LOG
        WHERE LOAD_ID = P_BATCH_ID;


        DBMS_OUTPUT.PUT_LINE('================================');
        DBMS_OUTPUT.PUT_LINE('SKILLMATCH ETL LOAD SUMMARY');
        DBMS_OUTPUT.PUT_LINE('================================');

        DBMS_OUTPUT.PUT_LINE(
            'Batch ID: ' || P_BATCH_ID
        );

        DBMS_OUTPUT.PUT_LINE(
            'Dataset: ' || V_DATASET_NAME
        );

        DBMS_OUTPUT.PUT_LINE(
            'Total rows: ' || V_TOTAL
        );

        DBMS_OUTPUT.PUT_LINE(
            'Loaded rows: ' || V_LOADED
        );

        DBMS_OUTPUT.PUT_LINE(
            'Rejected rows: ' || V_REJECTED
        );

        DBMS_OUTPUT.PUT_LINE(
            'Status: ' || V_STATUS
        );

        DBMS_OUTPUT.PUT_LINE(
            'Message: ' || V_MESSAGE
        );

        DBMS_OUTPUT.PUT_LINE('================================');


    EXCEPTION
        WHEN NO_DATA_FOUND THEN

            DBMS_OUTPUT.PUT_LINE(
                'No ETL batch found for ID ' || P_BATCH_ID
            );

            RAISE;

    END SHOW_LOAD_SUMMARY;


END SM_ETL_PKG;
/

--------------------------------------------------
-- 3. PACKAGE COMPILATION CHECK
--------------------------------------------------

SHOW ERRORS PACKAGE BODY SM_ETL_PKG;


PROMPT ==========================================
PROMPT ETL PACKAGE CREATION COMPLETED
PROMPT BULK COLLECT AND FORALL INCLUDED
PROMPT ==========================================



SELECT
    NAME,
    TYPE,
    LINE,
    TEXT
FROM USER_SOURCE
WHERE NAME = 'SM_ETL_PKG'
  AND TYPE = 'PACKAGE BODY'
  AND (
      UPPER(TEXT) LIKE '%BULK COLLECT%'
      OR UPPER(TEXT) LIKE '%FORALL%'
  )
ORDER BY LINE;



SELECT
    LOAD_ID,
    TOTAL_ROWS,
    LOADED_ROWS,
    REJECTED_ROWS,
    LOAD_STATUS
FROM SM_DATA_LOAD_LOG
ORDER BY LOAD_ID DESC;


SELECT TEXT
FROM USER_SOURCE
WHERE NAME = 'SM_ETL_PKG'
AND TYPE = 'PACKAGE BODY'
ORDER BY LINE;



SELECT
    R.STATUS1 AS ORIGINAL_STATUS,
    L.EMPLOYMENT_STATUS AS CLEANED_STATUS,
    COUNT(*) AS TOTAL_RECORDS
FROM SM_NISR_RAW R
JOIN SM_LFS_RECORDS L
    ON R.RAW_ROW_ID = L.SOURCE_ROW_NUMBER
GROUP BY
    R.STATUS1,
    L.EMPLOYMENT_STATUS
ORDER BY
    R.STATUS1,
    L.EMPLOYMENT_STATUS;
    
    
    