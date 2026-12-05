

  CREATE OR REPLACE EDITIONABLE PROCEDURE "LECTURER"."PR_AGRO_LOAD_MARKETS" (
    P_BATCH_ID IN NUMBER
)
AS
    V_INSERTED_COUNT NUMBER;
BEGIN

    MERGE INTO AGRO_MARKETS M
    USING (
        SELECT
            SOURCE_GEO_ID,
            MAX(MARKET_NAME) AS MARKET_NAME,
            MAX(DISTRICT) AS DISTRICT,
            MAX(PROVINCE) AS PROVINCE,
            MAX(LATITUDE_RAW) AS LATITUDE_RAW,
            MAX(LONGITUDE_RAW) AS LONGITUDE_RAW
        FROM AGRO_STG_MARKET_PRICES
        WHERE BATCH_ID = P_BATCH_ID
          AND PRODUCT_CODE = 'beans'
          AND SOURCE_GEO_ID IS NOT NULL
        GROUP BY SOURCE_GEO_ID
    ) S
    ON (M.SOURCE_GEO_ID = S.SOURCE_GEO_ID)

    WHEN NOT MATCHED THEN
        INSERT (
            SOURCE_GEO_ID,
            MARKET_NAME,
            DISTRICT,
            PROVINCE,
            COUNTRY,
            LATITUDE,
            LONGITUDE,
            IS_NATIONAL_AGGREGATE
        )
        VALUES (
            S.SOURCE_GEO_ID,
            S.MARKET_NAME,

            CASE
                WHEN S.SOURCE_GEO_ID = 'gid_rwa_national_average'
                THEN NULL
                WHEN S.DISTRICT = 'Administrative unit not available'
                THEN NULL
                ELSE S.DISTRICT
            END,

            CASE
                WHEN S.SOURCE_GEO_ID = 'gid_rwa_national_average'
                THEN NULL
                ELSE S.PROVINCE
            END,

            'Rwanda',

            CASE
                WHEN S.SOURCE_GEO_ID = 'gid_rwa_national_average'
                THEN NULL
                ELSE TO_NUMBER(
                    TRIM(S.LATITUDE_RAW)
                    DEFAULT NULL ON CONVERSION ERROR
                )
            END,

            CASE
                WHEN S.SOURCE_GEO_ID = 'gid_rwa_national_average'
                THEN NULL
                ELSE TO_NUMBER(
                    TRIM(S.LONGITUDE_RAW)
                    DEFAULT NULL ON CONVERSION ERROR
                )
            END,

            CASE
                WHEN S.SOURCE_GEO_ID = 'gid_rwa_national_average'
                THEN 'Y'
                ELSE 'N'
            END
        );

    V_INSERTED_COUNT := SQL%ROWCOUNT;

    DBMS_OUTPUT.PUT_LINE(
        'Market loading completed. Rows inserted: '
        || V_INSERTED_COUNT
    );

END PR_AGRO_LOAD_MARKETS;
/



  CREATE OR REPLACE EDITIONABLE PROCEDURE "LECTURER"."PR_AGRO_LOAD_PRICES" (
    P_BATCH_ID IN NUMBER
)
AS
    V_BATCH_COUNT       NUMBER := 0;
    V_TOTAL_ROWS        NUMBER := 0;
    V_VALID_ROWS        NUMBER := 0;
    V_REJECTED_ROWS     NUMBER := 0;
    V_INSERTED_ROWS     NUMBER := 0;

BEGIN
    -- 1. Verify that the import batch exists.
    SELECT COUNT(*)
    INTO V_BATCH_COUNT
    FROM AGRO_IMPORT_BATCHES
    WHERE BATCH_ID = P_BATCH_ID;

    IF V_BATCH_COUNT = 0 THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'Import batch does not exist.'
        );
    END IF;

    -- 2. Count all staging records for this batch.
    SELECT COUNT(*)
    INTO V_TOTAL_ROWS
    FROM AGRO_V_STG_PRICE_VALIDATION
    WHERE BATCH_ID = P_BATCH_ID;

    -- 3. Count valid records.
    SELECT COUNT(*)
    INTO V_VALID_ROWS
    FROM AGRO_V_STG_PRICE_VALIDATION
    WHERE BATCH_ID = P_BATCH_ID
      AND IS_VALID = 'Y';

    -- 4. Calculate rejected records.
    V_REJECTED_ROWS := V_TOTAL_ROWS - V_VALID_ROWS;

    -- 5. Insert valid records into the final price table.
    MERGE INTO AGRO_MARKET_PRICES T
    USING (
        SELECT
            MARKET_ID,
            PRODUCT_ID,
            BATCH_ID,
            PRICE_DATE,
            ORIGINAL_SOURCE_PRICE,
            OPEN_PRICE,
            HIGH_PRICE,
            LOW_PRICE,
            CLOSE_PRICE,
            INFLATION_RATE,
            INFLATION_TRUST_SCORE
        FROM AGRO_V_STG_PRICE_VALIDATION
        WHERE BATCH_ID = P_BATCH_ID
          AND IS_VALID = 'Y'
    ) S
    ON (
        T.MARKET_ID = S.MARKET_ID
        AND T.PRODUCT_ID = S.PRODUCT_ID
        AND T.PRICE_DATE = S.PRICE_DATE
    )
    WHEN NOT MATCHED THEN
        INSERT (
            MARKET_ID,
            PRODUCT_ID,
            BATCH_ID,
            PRICE_DATE,
            ORIGINAL_SOURCE_PRICE,
            OPEN_PRICE,
            HIGH_PRICE,
            LOW_PRICE,
            CLOSE_PRICE,
            INFLATION_RATE,
            INFLATION_TRUST_SCORE
        )
        VALUES (
            S.MARKET_ID,
            S.PRODUCT_ID,
            S.BATCH_ID,
            S.PRICE_DATE,
            S.ORIGINAL_SOURCE_PRICE,
            S.OPEN_PRICE,
            S.HIGH_PRICE,
            S.LOW_PRICE,
            S.CLOSE_PRICE,
            S.INFLATION_RATE,
            S.INFLATION_TRUST_SCORE
        );

    -- 6. Record rejected staging records.
    INSERT INTO AGRO_DATA_QUALITY_LOG (
        BATCH_ID,
        MARKET_ID,
        PRODUCT_ID,
        ISSUE_TYPE,
        ISSUE_DESCRIPTION,
        SEVERITY,
        RESOLUTION_STATUS,
        DETECTED_AT
    )
    SELECT
        P_BATCH_ID,
        MARKET_ID,
        PRODUCT_ID,
        'INVALID_STAGING_RECORD',
        'Staging record ' || STG_ID || ': ' || ISSUE_REASON,
        'ERROR',
        'OPEN',
        SYSTIMESTAMP
    FROM AGRO_V_STG_PRICE_VALIDATION
    WHERE BATCH_ID = P_BATCH_ID
      AND IS_VALID = 'N'
      AND NOT EXISTS (
          SELECT 1
          FROM AGRO_DATA_QUALITY_LOG Q
          WHERE Q.BATCH_ID = P_BATCH_ID
            AND Q.ISSUE_TYPE = 'INVALID_STAGING_RECORD'
            AND Q.ISSUE_DESCRIPTION =
                'Staging record ' || AGRO_V_STG_PRICE_VALIDATION.STG_ID
                || ': ' || AGRO_V_STG_PRICE_VALIDATION.ISSUE_REASON
      );

    -- 7. Count actual records associated with this batch.
    SELECT COUNT(*)
    INTO V_INSERTED_ROWS
    FROM AGRO_MARKET_PRICES
    WHERE BATCH_ID = P_BATCH_ID;

    -- 8. Update import batch statistics.
    UPDATE AGRO_IMPORT_BATCHES
    SET
        TOTAL_RECORDS = V_TOTAL_ROWS,
        INSERTED_RECORDS = V_INSERTED_ROWS,
        REJECTED_RECORDS = V_REJECTED_ROWS,
        IMPORT_COMPLETED_AT = SYSTIMESTAMP,
        BATCH_STATUS =
            CASE
                WHEN V_REJECTED_ROWS = 0 THEN 'COMPLETED'
                WHEN V_INSERTED_ROWS > 0 THEN 'PARTIAL'
                ELSE 'FAILED'
            END
    WHERE BATCH_ID = P_BATCH_ID;

    -- 9. Display processing results.
    DBMS_OUTPUT.PUT_LINE(
        'Total staging records: ' || V_TOTAL_ROWS
    );

    DBMS_OUTPUT.PUT_LINE(
        'Valid staging records: ' || V_VALID_ROWS
    );

    DBMS_OUTPUT.PUT_LINE(
        'Rejected staging records: ' || V_REJECTED_ROWS
    );

    DBMS_OUTPUT.PUT_LINE(
        'Records in final price table for batch: ' || V_INSERTED_ROWS
    );

    DBMS_OUTPUT.PUT_LINE(
        'Price loading completed successfully.'
    );

END PR_AGRO_LOAD_PRICES;
/

