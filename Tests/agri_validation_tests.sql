-- Check compilation status
SELECT object_type, status 
FROM user_objects 
WHERE object_name = 'AGRIFIN_VALIDATION_FNS' 
ORDER BY object_type;

-- Test each function individually
SET SERVEROUTPUT ON;
DECLARE
    v_wfp_market_id clean_wfp_prices.market_id%TYPE;
    v_commodity clean_wfp_prices.commodity%TYPE;
BEGIN
    SELECT market_id, commodity
    INTO v_wfp_market_id, v_commodity
    FROM (
        SELECT market_id, commodity
        FROM clean_wfp_prices
        ORDER BY price_date DESC
    )
    WHERE ROWNUM = 1;

    DBMS_OUTPUT.PUT_LINE('Test 1 - Active Farmer: ' || 
        CASE WHEN agrifin_validation_fns.fn_is_active_farmer(1) THEN 'PASS' ELSE 'FAIL' END);
    
    -- Prints 0 when no matching prices exist within the function's 3-month window.
    DBMS_OUTPUT.PUT_LINE('Test 2 - WFP Avg Price: ' ||
        agrifin_validation_fns.fn_get_wfp_avg_price(v_wfp_market_id, v_commodity));
    
    DBMS_OUTPUT.PUT_LINE('Test 3 - Max Loan: ' || 
        agrifin_validation_fns.fn_calc_max_loan(1));
    
    DBMS_OUTPUT.PUT_LINE('Test 4 - Interest Rate: ' || 
        agrifin_validation_fns.fn_calc_interest_rate(75));
END;
/