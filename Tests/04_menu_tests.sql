SET SERVEROUTPUT ON

DECLARE
    v_suffix VARCHAR2(12) := SUBSTR(RAWTOHEX(SYS_GUID()), 1, 12);
    v_farmer_id farmers.farmer_id%TYPE;
    v_harvest_id harvests.harvest_id%TYPE;
    v_loan_id loans.loan_id%TYPE;
    v_market clean_wfp_prices.market_name%TYPE;
    v_commodity clean_wfp_prices.commodity%TYPE;
    v_wfp_avg NUMBER;
    v_harvest_price NUMBER(10,2);
    v_harvest_status harvests.status%TYPE;
    v_max_loan NUMBER(12,2);
    v_interest_rate loans.interest_rate%TYPE;
    v_audit_count PLS_INTEGER;
BEGIN
    SAVEPOINT agrifin_menu_tests;

    INSERT INTO farmers (national_id, full_name, phone, district)
    VALUES ('MEN' || v_suffix, 'Menu Test Farmer', '250' || v_suffix, 'Test')
    RETURNING farmer_id INTO v_farmer_id;

    SELECT market_name, commodity, avg_price
    INTO v_market, v_commodity, v_wfp_avg
    FROM (
        SELECT market_name, commodity, AVG(price_rwf) AS avg_price
        FROM clean_wfp_prices
        WHERE price_date >= ADD_MONTHS(SYSDATE, -6)
        GROUP BY market_name, commodity
        HAVING AVG(price_rwf) > 0
    )
    WHERE ROWNUM = 1;

    v_harvest_price := ROUND(v_wfp_avg * 1.5, 2);
    agrifin_utils_pkg.pr_submit_harvest(
        v_farmer_id, v_market, v_commodity, 10, v_harvest_price, SYSDATE
    );

    SELECT harvest_id, status
    INTO v_harvest_id, v_harvest_status
    FROM harvests
    WHERE farmer_id = v_farmer_id;

    IF v_harvest_status <> 'PENDING' THEN
        RAISE_APPLICATION_ERROR(-20970, 'Price deviation did not set PENDING status.');
    END IF;

    SELECT COUNT(*)
    INTO v_audit_count
    FROM price_deviation_alerts
    WHERE harvest_id = v_harvest_id;

    IF v_audit_count <> 1 THEN
        RAISE_APPLICATION_ERROR(-20971, 'Price alert did not use the generated harvest ID.');
    END IF;

    UPDATE harvests
    SET status = 'VERIFIED'
    WHERE harvest_id = v_harvest_id;

    v_max_loan := agrifin_utils_pkg.fn_calc_max_loan(v_farmer_id);
    agrifin_utils_pkg.pr_apply_loan(
        v_farmer_id, v_harvest_id, ROUND(v_max_loan / 2, 2), 6
    );

    SELECT loan_id, interest_rate
    INTO v_loan_id, v_interest_rate
    FROM loans
    WHERE farmer_id = v_farmer_id;

    IF v_interest_rate IS NULL OR v_interest_rate <= 0
       OR v_interest_rate > 0.15 THEN
        RAISE_APPLICATION_ERROR(-20972, 'Loan interest rate was not set correctly.');
    END IF;

    SELECT COUNT(*)
    INTO v_audit_count
    FROM transaction_audit
    WHERE table_name = 'LOANS'
      AND record_id = v_loan_id
      AND action = 'INSERT';

    IF v_audit_count <> 1 THEN
        RAISE_APPLICATION_ERROR(-20973, 'Loan audit record was not created.');
    END IF;

    agrifin_menu(3, p_farmer_id => v_farmer_id);

    ROLLBACK TO agrifin_menu_tests;
    DBMS_OUTPUT.PUT_LINE('AgriFin menu/package/price-alert test passed; test data rolled back.');
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO agrifin_menu_tests;
        RAISE;
END;
/
