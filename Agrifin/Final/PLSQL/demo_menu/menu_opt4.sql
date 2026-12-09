ACCEPT v_proposed_rate NUMBER PROMPT 'Enter proposed interest rate (%): '

BEGIN
    agrifin_demo_pkg.test_br4_interest_rate(&v_proposed_rate);
END;
/
