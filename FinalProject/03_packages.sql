SET SERVEROUTPUT ON

BEGIN
    -- Test 1: Valid Admin
    BEGIN
        tariff_mgmt_pkg.check_user_access(1, 'Admin');
        DBMS_OUTPUT.PUT_LINE('Test 1: PASS (Admin allowed)');
    EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('Test 1: FAIL - ' || SQLERRM); END;

    -- Test 2: Valid Trader (trying to do an Analyst action)
    BEGIN
        tariff_mgmt_pkg.check_user_access(3, 'Analyst');
        DBMS_OUTPUT.PUT_LINE('Test 2: FAIL (Trader should not be allowed)');
    EXCEPTION WHEN OTHERS THEN 
        IF SQLCODE = -20002 THEN DBMS_OUTPUT.PUT_LINE('Test 2: PASS (Unauthorized blocked)');
        ELSE DBMS_OUTPUT.PUT_LINE('Test 2: FAIL - ' || SQLERRM); END IF;
    END;

    -- Test 3: Inactive User (User ID 4 was created as inactive)
    BEGIN
        tariff_mgmt_pkg.check_user_access(4, 'Trader');
        DBMS_OUTPUT.PUT_LINE('Test 3: FAIL (Inactive should be blocked)');
    EXCEPTION WHEN OTHERS THEN 
        IF SQLCODE = -20001 THEN DBMS_OUTPUT.PUT_LINE('Test 3: PASS (Inactive blocked)');
        ELSE DBMS_OUTPUT.PUT_LINE('Test 3: FAIL - ' || SQLERRM); END IF;
    END;
END;
/