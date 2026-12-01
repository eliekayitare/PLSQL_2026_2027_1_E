CREATE OR REPLACE PACKAGE agrifin_constants_pkg IS
    -- Price validation bounds
    c_min_price_rwf       CONSTANT NUMBER := 10;
    c_max_price_rwf       CONSTANT NUMBER := 50000;
    c_price_deviation_pct CONSTANT NUMBER := 0.20;  -- ±20%
    
    -- Loan rules
    c_max_loan_to_harvest_pct CONSTANT NUMBER := 0.50;  -- 50%
    c_max_interest_rate         CONSTANT NUMBER := 0.15;  -- 15% cap
    
    -- Credit scoring
    c_credit_score_increase     CONSTANT PLS_INTEGER := 10;
    c_credit_score_decrease     CONSTANT PLS_INTEGER := 25;
    
    -- Error codes
    e_inactive_farmer           CONSTANT PLS_INTEGER := -20001;
    e_loan_exceeds_limit        CONSTANT PLS_INTEGER := -20003;
    e_unauthorized_action       CONSTANT PLS_INTEGER := -20004;
END agrifin_constants_pkg;
/