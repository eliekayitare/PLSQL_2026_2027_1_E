SET SERVEROUTPUT ON;
DECLARE
    v_msg VARCHAR2(1000);
    v_officer_id NUMBER;
    v_input_id NUMBER;
    v_farmer_id NUMBER;
BEGIN
    -- Find an active officer and valid input
    SELECT officer_id INTO v_officer_id FROM officers WHERE status = 'Active' AND ROWNUM = 1;
    SELECT input_id INTO v_input_id FROM inputs WHERE ROWNUM = 1;

    -- ==========================================
    -- TEST 1: Inactive Officer (Should be BLOCKED)
    -- ==========================================
    DBMS_OUTPUT.PUT_LINE('--- TEST 1: Inactive Officer ---');
    UPDATE officers SET status = 'Inactive' WHERE officer_id = v_officer_id;
    
    pkg_agri_subsidy.pr_distribute_fertilizer(v_officer_id, 1, v_input_id, 2, v_msg);
    DBMS_OUTPUT.PUT_LINE('Result: ' || v_msg);
    
    -- Reset the officer back to active
    UPDATE officers SET status = 'Active' WHERE officer_id = v_officer_id;

    -- ==========================================
    -- TEST 2: Active Officer (Should SUCCEED)
    -- ==========================================
    DBMS_OUTPUT.PUT_LINE('--- TEST 2: Active Officer ---');
    
    -- Find a farmer who has land but has NEVER received fertilizer yet
    SELECT f.farmer_id INTO v_farmer_id 
    FROM farmers f 
    JOIN land_parcels lp ON f.farmer_id = lp.farmer_id
    WHERE f.farmer_id NOT IN (SELECT farmer_id FROM distributions)
    AND ROWNUM = 1;
    
    pkg_agri_subsidy.pr_distribute_fertilizer(v_officer_id, v_farmer_id, v_input_id, 2, v_msg);
    DBMS_OUTPUT.PUT_LINE('Result: ' || v_msg);
    
    ROLLBACK;
END;
/