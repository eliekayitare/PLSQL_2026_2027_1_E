-- Check compilation status
SELECT object_type, status 
FROM user_objects 
WHERE object_name = 'AGRIFIN_VALIDATION_FNS' 
ORDER BY object_type;

-- Test each function individually
SET SERVEROUTPUT ON;
BEGIN
    DBMS_OUTPUT.PUT_LINE('Test 1 - Active Farmer: ' || 
        CASE WHEN agrifin_validation_fns.fn_is_active_farmer(1) THEN 'PASS' ELSE 'FAIL' END);
    
    DBMS_OUTPUT.PUT_LINE('Test 2 - WFP Avg Price: ' || 
        agrifin_validation_fns.fn_get_wfp_avg_price(1076, 'MAIZE'));
    
    DBMS_OUTPUT.PUT_LINE('Test 3 - Max Loan: ' || 
        agrifin_validation_fns.fn_calc_max_loan(1));
    
    DBMS_OUTPUT.PUT_LINE('Test 4 - Interest Rate: ' || 
        agrifin_validation_fns.fn_calc_interest_rate(75));
END;
/