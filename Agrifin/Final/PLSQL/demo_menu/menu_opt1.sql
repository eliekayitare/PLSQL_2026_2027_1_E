ACCEPT v_farmer_id NUMBER PROMPT 'Enter Farmer ID: '

BEGIN
    agrifin_demo_pkg.test_br1_farmer_status(&v_farmer_id);
END;
/
