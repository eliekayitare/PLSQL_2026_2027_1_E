
SET SERVEROUTPUT ON;

DECLARE
    v_invalid_count NUMBER := 0;
    v_inserted_count NUMBER := 0;
BEGIN

    -- 1. Reject non-positive prices for 2023 and 2024
    UPDATE STG_PRICE_OBSERVATIONS
    SET
        VALIDATION_STATUS = 'REJECTED',
        VALIDATION_MESSAGE =
            NVL(VALIDATION_MESSAGE, '') ||
            CASE
                WHEN TO_NUMBER(TRIM(RAW_PRICE)) <= 0
                THEN 'Local price must be greater than zero; '
                ELSE ''
            END ||
            CASE
                WHEN RAW_USDPRICE IS NOT NULL
                 AND TO_NUMBER(TRIM(RAW_USDPRICE)) <= 0
                THEN 'USD price must be greater than zero; '
                ELSE ''
            END
    WHERE LOAD_RUN_ID IN (1, 2)
      AND VALIDATION_STATUS = 'ACCEPTED'
      AND (
          TO_NUMBER(TRIM(RAW_PRICE)) <= 0
          OR (
              RAW_USDPRICE IS NOT NULL
              AND TO_NUMBER(TRIM(RAW_USDPRICE)) <= 0
          )
      );

    v_invalid_count := SQL%ROWCOUNT;

    -- 2. Load accepted historical observations
    INSERT INTO PRICE_OBSERVATIONS (
        STAGE_ID,
        MARKET_ID,
        COMMODITY_ID,
        UNIT_ID,
        CURRENCY_CODE,
        OBSERVATION_DATE,
        LOCAL_PRICE,
        USD_PRICE,
        PRICE_FLAG,
        PRICE_TYPE
    )
    SELECT
        S.STAGE_ID,
        M.MARKET_ID,
        CO.COMMODITY_ID,
        U.UNIT_ID,
        CU.CURRENCY_CODE,
        TO_DATE(TRIM(S.RAW_DATE), 'YYYY-MM-DD'),
        TO_NUMBER(TRIM(S.RAW_PRICE)),
        CASE
            WHEN S.RAW_USDPRICE IS NULL THEN NULL
            ELSE TO_NUMBER(TRIM(S.RAW_USDPRICE))
        END,
        TRIM(S.RAW_PRICEFLAG),
        TRIM(S.RAW_PRICETYPE)
    FROM STG_PRICE_OBSERVATIONS S

    JOIN COUNTRIES CTRY
      ON UPPER(TRIM(CTRY.COUNTRY_ISO3)) =
         UPPER(TRIM(S.RAW_COUNTRYISO3))

    JOIN MARKETS M
      ON M.COUNTRY_ID = CTRY.COUNTRY_ID
     AND M.WFP_MARKET_ID =
         TO_NUMBER(TRIM(S.RAW_MARKET_ID))

    JOIN COMMODITIES CO
      ON CO.WFP_COMMODITY_ID =
         TO_NUMBER(TRIM(S.RAW_COMMODITY_ID))

    JOIN UNITS U
      ON UPPER(TRIM(U.UNIT_CODE)) =
         UPPER(TRIM(S.RAW_UNIT))

    JOIN CURRENCIES CU
      ON UPPER(TRIM(CU.CURRENCY_CODE)) =
         UPPER(TRIM(S.RAW_CURRENCY))

    WHERE S.LOAD_RUN_ID IN (1, 2)
      AND S.VALIDATION_STATUS = 'ACCEPTED'
      AND NOT EXISTS (
          SELECT 1
          FROM PRICE_OBSERVATIONS P
          WHERE P.STAGE_ID = S.STAGE_ID
      );

    v_inserted_count := SQL%ROWCOUNT;

    COMMIT;

    DBMS_OUTPUT.PUT_LINE(
        'Invalid price records rejected: ' || v_invalid_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Historical price observations inserted: ' || v_inserted_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Historical data loading completed successfully.'
    );

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('LOADING FAILED: ' || SQLERRM);
        RAISE;
END;
/
