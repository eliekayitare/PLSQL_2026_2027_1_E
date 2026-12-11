-- STEP 3: VALIDATE STAGING PRICE OBSERVATIONS
-- LOAD RUN: 3

MERGE INTO STG_PRICE_OBSERVATIONS S
USING (
    SELECT
        S.STAGE_ID,

        RTRIM(
            CASE
                WHEN S.RAW_COUNTRYISO3 IS NULL
                THEN 'Missing country code; '
            END ||

            CASE
                WHEN S.RAW_COUNTRYISO3 IS NOT NULL
                 AND NOT EXISTS (
                    SELECT 1
                    FROM COUNTRIES C
                    WHERE UPPER(TRIM(C.COUNTRY_ISO3)) =
                          UPPER(TRIM(S.RAW_COUNTRYISO3))
                 )
                THEN 'Unknown country; '
            END ||

            CASE
                WHEN S.RAW_MARKET IS NULL
                THEN 'Missing market; '
                WHEN NOT EXISTS (
                    SELECT 1
                    FROM MARKETS M
                    JOIN COUNTRIES C
                      ON C.COUNTRY_ID = M.COUNTRY_ID
                    WHERE C.COUNTRY_ISO3 = S.RAW_COUNTRYISO3
                      AND (
                          TO_CHAR(M.WFP_MARKET_ID) =
                              TRIM(S.RAW_MARKET_ID)
                          OR UPPER(TRIM(M.MARKET_NAME)) =
                              UPPER(TRIM(S.RAW_MARKET))
                      )
                 )
                THEN 'Unknown market; '
            END ||

            CASE
                WHEN S.RAW_COMMODITY IS NULL
                THEN 'Missing commodity; '
                WHEN NOT EXISTS (
                    SELECT 1
                    FROM COMMODITIES C
                    WHERE TO_CHAR(C.WFP_COMMODITY_ID) =
                              TRIM(S.RAW_COMMODITY_ID)
                       OR UPPER(TRIM(C.COMMODITY_NAME)) =
                              UPPER(TRIM(S.RAW_COMMODITY))
                )
                THEN 'Unknown commodity; '
            END ||

            CASE
                WHEN S.RAW_CATEGORY IS NULL
                  OR NOT EXISTS (
                    SELECT 1
                    FROM COMMODITIES C
                    JOIN COMMODITY_CATEGORIES CC
                      ON CC.CATEGORY_ID = C.CATEGORY_ID
                    WHERE (
                        TO_CHAR(C.WFP_COMMODITY_ID) =
                            TRIM(S.RAW_COMMODITY_ID)
                        OR UPPER(TRIM(C.COMMODITY_NAME)) =
                            UPPER(TRIM(S.RAW_COMMODITY))
                    )
                    AND UPPER(TRIM(CC.CATEGORY_NAME)) =
                        UPPER(TRIM(S.RAW_CATEGORY))
                )
                THEN 'Invalid commodity category; '
            END ||

            CASE
                WHEN S.RAW_UNIT IS NULL
                  OR NOT EXISTS (
                    SELECT 1
                    FROM UNITS U
                    WHERE UPPER(TRIM(U.UNIT_CODE)) =
                          UPPER(TRIM(S.RAW_UNIT))
                )
                THEN 'Unknown unit; '
            END ||

            CASE
                WHEN S.RAW_CURRENCY IS NULL
                  OR NOT EXISTS (
                    SELECT 1
                    FROM CURRENCIES C
                    WHERE UPPER(TRIM(C.CURRENCY_CODE)) =
                          UPPER(TRIM(S.RAW_CURRENCY))
                )
                THEN 'Unknown currency; '
            END ||

            CASE
                WHEN S.RAW_DATE IS NULL
                  OR VALIDATE_CONVERSION(
                       TRIM(S.RAW_DATE) AS DATE,
                       'YYYY-MM-DD'
                  ) = 0
                THEN 'Invalid observation date; '
            END ||

            CASE
                WHEN S.RAW_PRICE IS NULL
                  OR VALIDATE_CONVERSION(
                       TRIM(S.RAW_PRICE) AS NUMBER
                  ) = 0
                THEN 'Invalid local price; '
            END ||

            CASE
                WHEN S.RAW_USDPRICE IS NOT NULL
                 AND VALIDATE_CONVERSION(
                       TRIM(S.RAW_USDPRICE) AS NUMBER
                 ) = 0
                THEN 'Invalid USD price; '
            END ||

            CASE
                WHEN S.RAW_PRICEFLAG IS NULL
                THEN 'Missing price flag; '
            END ||

            CASE
                WHEN S.RAW_PRICETYPE IS NULL
                THEN 'Missing price type; '
            END,
            '; '
        ) AS VALIDATION_MESSAGE

    FROM STG_PRICE_OBSERVATIONS S
    WHERE S.LOAD_RUN_ID IN (1, 2)
      AND S.VALIDATION_STATUS = 'PENDING'

) V

ON (S.STAGE_ID = V.STAGE_ID)

WHEN MATCHED THEN UPDATE SET

    S.VALIDATION_STATUS =
        CASE
            WHEN V.VALIDATION_MESSAGE IS NULL
            THEN 'ACCEPTED'
            ELSE 'REJECTED'
        END,

    S.VALIDATION_MESSAGE =
        V.VALIDATION_MESSAGE;

COMMIT;
