-- Validation package status
SELECT object_type, status
FROM user_objects
WHERE object_name = 'AGRIFIN_VALIDATION_FNS'
ORDER BY object_type;

SET SERVEROUTPUT ON;
DECLARE
    v_farmer_id      farmers.farmer_id%TYPE;
    v_market_id      markets.market_id%TYPE;
    v_commodity_id   commodities.commodity_id%TYPE;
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
        SELECT market_id, commodity_id
        INTO v_market_id, v_commodity_id
        FROM (
            SELECT b.market_id,
                   b.commodity_id,
                   b.benchmark_date AS observed_on,
                   1 AS source_priority
            FROM market_price_benchmarks b
            WHERE b.benchmark_date >= ADD_MONTHS(TRUNC(SYSDATE), -3)
              AND b.benchmark_date <= TRUNC(SYSDATE)

            UNION ALL

            SELECT m.market_id,
                   c.commodity_id,
                   MAX(p.price_date) AS observed_on,
                   2 AS source_priority
            FROM clean_wfp_prices p
            JOIN markets m
              ON m.wfp_market_id = p.market_id
            JOIN commodities c
              ON UPPER(TRIM(c.name)) = UPPER(TRIM(p.commodity))
            WHERE p.price_date >= ADD_MONTHS(TRUNC(SYSDATE), -3)
              AND p.price_date <= TRUNC(SYSDATE)
            GROUP BY m.market_id, c.commodity_id
        )
        ORDER BY source_priority, observed_on DESC
        FETCH FIRST 1 ROW ONLY;

        v_avg_price := agrifin_validation_fns.fn_get_benchmark_price(
            v_market_id,
            v_commodity_id
        );
        IF v_avg_price > 0 THEN
            DBMS_OUTPUT.PUT_LINE('Market benchmark check PASS: ' || v_avg_price);
        ELSE
            RAISE_APPLICATION_ERROR(-20981, 'A recent market benchmark returned no price.');
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE(
                'Benchmark check SKIPPED: no daily or mapped WFP prices in the last three months.'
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

    BEGIN
        SELECT farmer_id
        INTO v_farmer_id
        FROM farmers
        WHERE ROWNUM = 1;

        v_interest_rate := agrifin_validation_fns.fn_calc_interest_rate(v_farmer_id);
        IF v_interest_rate BETWEEN 0 AND agrifin_constants_pkg.c_max_interest_rate THEN
            DBMS_OUTPUT.PUT_LINE('Interest-rate check PASS: ' || v_interest_rate);
        ELSE
            RAISE_APPLICATION_ERROR(
                -20983,
                'Calculated interest rate is outside allowed bounds.'
            );
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Interest-rate check SKIPPED: no farmer fixtures exist.');
    END;
END;
/
