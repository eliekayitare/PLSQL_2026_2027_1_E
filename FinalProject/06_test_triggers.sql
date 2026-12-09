SET SERVEROUTPUT ON;
BEGIN
    -- Try to give 10,000 bags to Farmer 1 (this should fail!)
    INSERT INTO distributions (distribution_id, farmer_id, officer_id, input_id, quantity_given)
    VALUES (seq_distribution.NEXTVAL, 1, 1, 1, 10000);
    
    DBMS_OUTPUT.PUT_LINE('ERROR: The trigger did not work!');
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('TEST PASSED - SYSTEM BLOCKED FRAUD:');
        DBMS_OUTPUT.PUT_LINE(SQLERRM);
END;
/