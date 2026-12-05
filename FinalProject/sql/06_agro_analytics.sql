


  CREATE OR REPLACE EDITIONABLE PACKAGE "LECTURER"."PKG_AGRO_ANALYTICS"
AS
    PROCEDURE PR_MONTHLY_PRICE_TREND (
        P_PRODUCT_ID IN NUMBER,
        P_MARKET_ID  IN NUMBER,
        P_FROM_DATE  IN DATE,
        P_TO_DATE    IN DATE,
        P_RESULTS    OUT SYS_REFCURSOR
    );

    PROCEDURE PR_PROVINCE_PRICE_COMPARISON (
        P_PRODUCT_ID IN NUMBER,
        P_FROM_DATE  IN DATE,
        P_TO_DATE    IN DATE,
        P_RESULTS    OUT SYS_REFCURSOR
    );
    PROCEDURE PR_MARKET_PRICE_RANKING (
        P_PRODUCT_ID IN NUMBER,
        P_FROM_DATE  IN DATE,
        P_TO_DATE    IN DATE,
        P_RESULTS    OUT SYS_REFCURSOR
    );

END PKG_AGRO_ANALYTICS;
/
CREATE OR REPLACE EDITIONABLE PACKAGE BODY "LECTURER"."PKG_AGRO_ANALYTICS"
AS

    PROCEDURE PR_MONTHLY_PRICE_TREND (
        P_PRODUCT_ID IN NUMBER,
        P_MARKET_ID  IN NUMBER,
        P_FROM_DATE  IN DATE,
        P_TO_DATE    IN DATE,
        P_RESULTS    OUT SYS_REFCURSOR
    )
    IS
    BEGIN
        IF P_PRODUCT_ID IS NULL
           OR P_MARKET_ID IS NULL
           OR P_FROM_DATE IS NULL
           OR P_TO_DATE IS NULL THEN

            RAISE_APPLICATION_ERROR(
                -20101,
                'All price trend parameters are required.'
            );
        END IF;

        IF P_FROM_DATE > P_TO_DATE THEN
            RAISE_APPLICATION_ERROR(
                -20102,
                'Start date cannot be after end date.'
            );
        END IF;

        OPEN P_RESULTS FOR
            WITH MONTHLY_DATA AS (
                SELECT
                    TRUNC(PRICE_DATE, 'MM') AS PRICE_MONTH,
                    ROUND(AVG(CLOSE_PRICE), 2) AS AVG_ESTIMATED_CLOSE_PRICE,
                    ROUND(MIN(CLOSE_PRICE), 2) AS MIN_ESTIMATED_CLOSE_PRICE,
                    ROUND(MAX(CLOSE_PRICE), 2) AS MAX_ESTIMATED_CLOSE_PRICE,
                    COUNT(CLOSE_PRICE) AS PRICE_OBSERVATIONS
                FROM AGRO_MARKET_PRICES
                WHERE PRODUCT_ID = P_PRODUCT_ID
                  AND MARKET_ID = P_MARKET_ID
                  AND PRICE_DATE >= TRUNC(P_FROM_DATE)
                  AND PRICE_DATE < TRUNC(P_TO_DATE) + 1
                  AND CLOSE_PRICE IS NOT NULL
                GROUP BY TRUNC(PRICE_DATE, 'MM')
            ),
            TREND_DATA AS (
                SELECT
                    MD.*,
                    LAG(AVG_ESTIMATED_CLOSE_PRICE)
                    OVER (ORDER BY PRICE_MONTH)
                    AS PREVIOUS_MONTH_AVG_PRICE
                FROM MONTHLY_DATA MD
            )
            SELECT
                PRICE_MONTH,
                AVG_ESTIMATED_CLOSE_PRICE,
                MIN_ESTIMATED_CLOSE_PRICE,
                MAX_ESTIMATED_CLOSE_PRICE,
                PRICE_OBSERVATIONS,
                PREVIOUS_MONTH_AVG_PRICE,
                CASE
                    WHEN PREVIOUS_MONTH_AVG_PRICE IS NOT NULL
                         AND PREVIOUS_MONTH_AVG_PRICE <> 0
                    THEN ROUND(
                        (
                            AVG_ESTIMATED_CLOSE_PRICE -
                            PREVIOUS_MONTH_AVG_PRICE
                        ) / PREVIOUS_MONTH_AVG_PRICE * 100,
                        2
                    )
                END AS MONTHLY_CHANGE_PERCENT
            FROM TREND_DATA
            ORDER BY PRICE_MONTH;

    END PR_MONTHLY_PRICE_TREND;


    PROCEDURE PR_PROVINCE_PRICE_COMPARISON (
        P_PRODUCT_ID IN NUMBER,
        P_FROM_DATE  IN DATE,
        P_TO_DATE    IN DATE,
        P_RESULTS    OUT SYS_REFCURSOR
    )
    IS
    BEGIN
        IF P_PRODUCT_ID IS NULL
           OR P_FROM_DATE IS NULL
           OR P_TO_DATE IS NULL THEN

            RAISE_APPLICATION_ERROR(
                -20103,
                'Product and date parameters are required.'
            );
        END IF;

        IF P_FROM_DATE > P_TO_DATE THEN
            RAISE_APPLICATION_ERROR(
                -20104,
                'Start date cannot be after end date.'
            );
        END IF;

        OPEN P_RESULTS FOR
            SELECT
                M.PROVINCE,
                COUNT(DISTINCT M.MARKET_ID) AS NUMBER_OF_MARKETS,
                COUNT(P.PRICE_ID) AS PRICE_OBSERVATIONS,
                ROUND(AVG(P.CLOSE_PRICE), 2)
                    AS AVG_ESTIMATED_CLOSE_PRICE,
                ROUND(MIN(P.CLOSE_PRICE), 2)
                    AS LOWEST_ESTIMATED_CLOSE_PRICE,
                ROUND(MAX(P.CLOSE_PRICE), 2)
                    AS HIGHEST_ESTIMATED_CLOSE_PRICE
            FROM AGRO_MARKETS M
            JOIN AGRO_MARKET_PRICES P
                ON M.MARKET_ID = P.MARKET_ID
            WHERE P.PRODUCT_ID = P_PRODUCT_ID
              AND M.IS_NATIONAL_AGGREGATE = 'N'
              AND P.PRICE_DATE >= TRUNC(P_FROM_DATE)
              AND P.PRICE_DATE < TRUNC(P_TO_DATE) + 1
              AND P.CLOSE_PRICE IS NOT NULL
            GROUP BY M.PROVINCE
            ORDER BY AVG(P.CLOSE_PRICE) DESC;

    END PR_PROVINCE_PRICE_COMPARISON;


    PROCEDURE PR_MARKET_PRICE_RANKING (
        P_PRODUCT_ID IN NUMBER,
        P_FROM_DATE  IN DATE,
        P_TO_DATE    IN DATE,
        P_RESULTS    OUT SYS_REFCURSOR
    )
    IS
    BEGIN
        IF P_PRODUCT_ID IS NULL
           OR P_FROM_DATE IS NULL
           OR P_TO_DATE IS NULL THEN

            RAISE_APPLICATION_ERROR(
                -20103,
                'All market ranking parameters are required.'
            );
        END IF;

        IF P_FROM_DATE > P_TO_DATE THEN
            RAISE_APPLICATION_ERROR(
                -20104,
                'Start date cannot be after end date.'
            );
        END IF;

        OPEN P_RESULTS FOR
            SELECT
                M.MARKET_ID,
                M.MARKET_NAME,
                M.DISTRICT,
                M.PROVINCE,
                COUNT(P.PRICE_ID) AS PRICE_OBSERVATIONS,
                ROUND(AVG(P.CLOSE_PRICE), 2)
                    AS AVG_ESTIMATED_CLOSE_PRICE,
                ROUND(MIN(P.CLOSE_PRICE), 2)
                    AS LOWEST_ESTIMATED_CLOSE_PRICE,
                ROUND(MAX(P.CLOSE_PRICE), 2)
                    AS HIGHEST_ESTIMATED_CLOSE_PRICE,
                DENSE_RANK() OVER (
                    ORDER BY AVG(P.CLOSE_PRICE) DESC
                ) AS MARKET_RANK
            FROM AGRO_MARKETS M
            JOIN AGRO_MARKET_PRICES P
                ON M.MARKET_ID = P.MARKET_ID
            WHERE P.PRODUCT_ID = P_PRODUCT_ID
              AND M.IS_NATIONAL_AGGREGATE = 'N'
              AND P.PRICE_DATE >= TRUNC(P_FROM_DATE)
              AND P.PRICE_DATE < TRUNC(P_TO_DATE) + 1
              AND P.CLOSE_PRICE IS NOT NULL
            GROUP BY
                M.MARKET_ID,
                M.MARKET_NAME,
                M.DISTRICT,
                M.PROVINCE
            ORDER BY AVG(P.CLOSE_PRICE) DESC;

    END PR_MARKET_PRICE_RANKING;


END PKG_AGRO_ANALYTICS;
/
