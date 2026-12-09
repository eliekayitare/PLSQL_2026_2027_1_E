ACCEPT v_farmer_id NUMBER PROMPT 'Enter Farmer ID: '
ACCEPT v_requested_amount NUMBER PROMPT 'Enter requested loan amount: '

BEGIN
    agrifin_demo_pkg.test_br3_loan_cap(
        &v_farmer_id,
        &v_requested_amount
    );
END;
/
