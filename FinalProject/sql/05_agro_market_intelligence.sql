

  CREATE OR REPLACE EDITIONABLE PACKAGE "LECTURER"."PKG_AGRO_MARKET_INTELLIGENCE" 
AS

    FUNCTION FN_AVG_CLOSE_PRICE (
        P_PRODUCT_ID IN NUMBER,
        P_MARKET_ID  IN NUMBER,
        P_FROM_DATE  IN DATE,
        P_TO_DATE    IN DATE
    ) RETURN NUMBER;


    FUNCTION FN_TRANSPORT_COST_PER_KG (
        P_ORIGIN_DISTRICT IN VARCHAR2,
        P_MARKET_ID       IN NUMBER,
        P_AS_OF_DATE      IN DATE
    ) RETURN NUMBER;


    PROCEDURE PR_COMPARE_MARKETS (
        P_PRODUCT_ID      IN NUMBER,
        P_ORIGIN_DISTRICT IN VARCHAR2,
        P_FROM_DATE       IN DATE,
        P_TO_DATE         IN DATE,
        P_AS_OF_DATE      IN DATE,
        P_RESULTS         OUT SYS_REFCURSOR
    );

END PKG_AGRO_MARKET_INTELLIGENCE;
/
CREATE OR REPLACE EDITIONABLE PACKAGE BODY "LECTURER"."PKG_AGRO_MARKET_INTELLIGENCE" 
AS

    FUNCTION FN_AVG_CLOSE_PRICE (
        P_PRODUCT_ID IN NUMBER,
        P_MARKET_ID  IN NUMBER,
        P_FROM_DATE  IN DATE,
        P_TO_DATE    IN DATE
    ) RETURN NUMBER
    IS
        V_AVG_PRICE NUMBER;
    BEGIN
        IF P_FROM_DATE IS NULL OR P_TO_DATE IS NULL THEN
            RAISE_APPLICATION_ERROR(-20001, 'Date parameters cannot be NULL.');
        END IF;

        IF P_FROM_DATE > P_TO_DATE THEN
            RAISE_APPLICATION_ERROR(-20002, 'Start date cannot be after end date.');
        END IF;

        SELECT AVG(CLOSE_PRICE)
        INTO V_AVG_PRICE
        FROM AGRO_MARKET_PRICES
        WHERE PRODUCT_ID = P_PRODUCT_ID
          AND MARKET_ID = P_MARKET_ID
          AND PRICE_DATE >= TRUNC(P_FROM_DATE)
          AND PRICE_DATE < TRUNC(P_TO_DATE) + 1
          AND CLOSE_PRICE IS NOT NULL;

        RETURN V_AVG_PRICE;
    END FN_AVG_CLOSE_PRICE;


    FUNCTION FN_TRANSPORT_COST_PER_KG (
        P_ORIGIN_DISTRICT IN VARCHAR2,
        P_MARKET_ID       IN NUMBER,
        P_AS_OF_DATE      IN DATE
    ) RETURN NUMBER
    IS
        V_COST_PER_KG NUMBER;
    BEGIN
        IF P_ORIGIN_DISTRICT IS NULL
           OR P_MARKET_ID IS NULL
           OR P_AS_OF_DATE IS NULL THEN
            RAISE_APPLICATION_ERROR(-20003, 'Transport parameters cannot be NULL.');
        END IF;

        SELECT MIN(
            CASE
                WHEN COST_BASIS = 'PER_KG'
                    THEN COST_AMOUNT
                WHEN COST_BASIS = 'PER_TRIP'
                     AND ESTIMATED_LOAD_KG > 0
                    THEN COST_AMOUNT / ESTIMATED_LOAD_KG
            END
        )
        INTO V_COST_PER_KG
        FROM AGRO_TRANSPORT_COSTS
        WHERE UPPER(TRIM(ORIGIN_DISTRICT)) =
              UPPER(TRIM(P_ORIGIN_DISTRICT))
          AND DESTINATION_MARKET_ID = P_MARKET_ID
          AND EFFECTIVE_FROM <= TRUNC(P_AS_OF_DATE)
          AND (EFFECTIVE_TO IS NULL
               OR EFFECTIVE_TO >= TRUNC(P_AS_OF_DATE));

        RETURN V_COST_PER_KG;
    END FN_TRANSPORT_COST_PER_KG;


    PROCEDURE PR_COMPARE_MARKETS (
        P_PRODUCT_ID      IN NUMBER,
        P_ORIGIN_DISTRICT IN VARCHAR2,
        P_FROM_DATE       IN DATE,
        P_TO_DATE         IN DATE,
        P_AS_OF_DATE      IN DATE,
        P_RESULTS         OUT SYS_REFCURSOR
    )
    IS
    BEGIN
        IF P_PRODUCT_ID IS NULL
           OR P_ORIGIN_DISTRICT IS NULL
           OR P_FROM_DATE IS NULL
           OR P_TO_DATE IS NULL
           OR P_AS_OF_DATE IS NULL THEN
            RAISE_APPLICATION_ERROR(-20004, 'All comparison parameters are required.');
        END IF;

        IF P_FROM_DATE > P_TO_DATE THEN
            RAISE_APPLICATION_ERROR(-20005, 'Start date cannot be after end date.');
        END IF;

        OPEN P_RESULTS FOR
            SELECT
                M.MARKET_ID,
                M.MARKET_NAME,
                M.DISTRICT,
                M.PROVINCE,

                FN_AVG_CLOSE_PRICE(
                    P_PRODUCT_ID,
                    M.MARKET_ID,
                    P_FROM_DATE,
                    P_TO_DATE
                ) AS AVG_ESTIMATED_CLOSE_PRICE,

                FN_TRANSPORT_COST_PER_KG(
                    P_ORIGIN_DISTRICT,
                    M.MARKET_ID,
                    P_AS_OF_DATE
                ) AS TRANSPORT_COST_PER_KG

            FROM AGRO_MARKETS M
            WHERE M.IS_NATIONAL_AGGREGATE = 'N'
              AND EXISTS (
                    SELECT 1
                    FROM AGRO_MARKET_PRICES MP
                    WHERE MP.MARKET_ID = M.MARKET_ID
                      AND MP.PRODUCT_ID = P_PRODUCT_ID
                      AND MP.PRICE_DATE >= TRUNC(P_FROM_DATE)
                      AND MP.PRICE_DATE < TRUNC(P_TO_DATE) + 1
                      AND MP.CLOSE_PRICE IS NOT NULL
              )
            ORDER BY AVG_ESTIMATED_CLOSE_PRICE DESC;

    END PR_COMPARE_MARKETS;

END PKG_AGRO_MARKET_INTELLIGENCE;
/

