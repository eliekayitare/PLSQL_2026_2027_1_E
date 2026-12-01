-- Validation package status
SELECT object_type, status
FROM user_objects
WHERE object_name = 'AGRIFIN_VALIDATION_FNS'
ORDER BY object_type;

SET SERVEROUTPUT ON;
DECLARE
    c_test_score CONSTANT farmers.credit_score%TYPE := 75;

    v_farmer_id      farmers.farmer_id%TYPE;
    v_wfp_market_id  clean_wfp_prices.market_id%TYPE;
    v_commodity      clean_wfp_prices.commodity%TYPE;
    v_avg_price      clean_wfp_prices.price_rwf%TYPE;
    v_max_loan       NUMBER;
    v_interest_rate  NUMBER;
BEGIN
    BEGIN
        SELECT farmer_id
        INTO v_farmer_id
        FROM farmers
        WHERE status = 'ACTIVE'
          AND ROWNUM = 1;

        IF agrifin_validation_fns.fn_is_active_farmer(v_farmer_id) THEN
            DBMS_OUTPUT.PUT_LINE('Active-farmer check PASS.');
        ELSE
            RAISE_APPLICATION_ERROR(-20980, 'An ACTIVE farmer was not recognized.');
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Active-farmer check SKIPPED: no farmer fixtures exist.');
    END;

    BEGIN
        SELECT market_id, commodity, avg_price
        INTO v_wfp_market_id, v_commodity, v_avg_price
        FROM (
            SELECT p.market_id,
                   p.commodity,
                   AVG(p.price_rwf) AS avg_price,
                   MAX(p.price_date) AS latest_price
            FROM clean_wfp_prices p
            JOIN markets m
              ON m.wfp_market_id = p.market_id
            JOIN commodities c
              ON UPPER(TRIM(c.name)) = UPPER(TRIM(p.commodity))
            WHERE p.price_date >= ADD_MONTHS(TRUNC(SYSDATE), -3)
            GROUP BY p.market_id, p.commodity
            ORDER BY latest_price DESC
        )
        WHERE ROWNUM = 1;

        v_avg_price := agrifin_validation_fns.fn_get_wfp_avg_price(
            v_wfp_market_id,
            v_commodity
        );
        IF v_avg_price > 0 THEN
            DBMS_OUTPUT.PUT_LINE('WFP average-price check PASS: ' || v_avg_price);
        ELSE
            RAISE_APPLICATION_ERROR(-20981, 'A recent WFP benchmark returned no average.');
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE(
                'WFP average-price check SKIPPED: no mapped prices in the last three months.'
            );
    END;

    BEGIN
        SELECT farmer_id
        INTO v_farmer_id
        FROM (
            SELECT farmer_id, MAX(season_year) AS latest_season
            FROM harvests
            WHERE season_year >= EXTRACT(YEAR FROM SYSDATE) - 2
            GROUP BY farmer_id
            ORDER BY latest_season DESC
        )
        WHERE ROWNUM = 1;

        v_max_loan := agrifin_validation_fns.fn_calc_max_loan(v_farmer_id);
        IF v_max_loan >= 0 THEN
            DBMS_OUTPUT.PUT_LINE('Maximum-loan calculation completed: ' || v_max_loan);
        ELSE
            RAISE_APPLICATION_ERROR(-20982, 'Maximum-loan calculation returned a negative value.');
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE(
                'Maximum-loan check SKIPPED: no recent harvest fixtures exist.'
            );
    END;

    v_interest_rate := agrifin_validation_fns.fn_calc_interest_rate(c_test_score);
    IF v_interest_rate BETWEEN 0 AND agrifin_constants_pkg.c_max_interest_rate THEN
        DBMS_OUTPUT.PUT_LINE('Interest-rate check PASS: ' || v_interest_rate);
    ELSE
        RAISE_APPLICATION_ERROR(-20983, 'Calculated interest rate is outside allowed bounds.');
    END IF;
END;
/
