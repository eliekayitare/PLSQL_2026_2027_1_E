CREATE OR REPLACE PACKAGE agrifin_exceptions_pkg IS
    PROCEDURE raise_inactive_farmer(p_farmer_id IN farmers.farmer_id%TYPE);
    PROCEDURE raise_price_deviation(p_harvest_id IN harvests.harvest_id%TYPE, 
                                    p_submitted IN NUMBER, p_wfp_avg IN NUMBER);
    PROCEDURE raise_loan_exceeds_limit(p_loan_id IN loans.loan_id%TYPE,
                                       p_requested IN NUMBER, p_max IN NUMBER);
END agrifin_exceptions_pkg;
/

CREATE OR REPLACE PACKAGE BODY agrifin_exceptions_pkg IS
    PROCEDURE raise_inactive_farmer(p_farmer_id IN farmers.farmer_id%TYPE) IS
    BEGIN
        RAISE_APPLICATION_ERROR(agrifin_constants_pkg.e_inactive_farmer,
            'Farmer ID ' || p_farmer_id || ' is not ACTIVE. Cannot proceed.');
    END raise_inactive_farmer;
    
    PROCEDURE raise_price_deviation(p_harvest_id IN harvests.harvest_id%TYPE,
                                    p_submitted IN NUMBER, p_wfp_avg IN NUMBER) IS
    BEGIN
        RAISE_APPLICATION_ERROR(agrifin_constants_pkg.e_price_deviation,
            'Harvest #' || p_harvest_id || ': Submitted price ' || p_submitted || 
            ' RWF deviates >±20% from WFP avg ' || p_wfp_avg || ' RWF.');
    END raise_price_deviation;
    
    PROCEDURE raise_loan_exceeds_limit(p_loan_id IN loans.loan_id%TYPE,
                                       p_requested IN NUMBER, p_max IN NUMBER) IS
    BEGIN
        RAISE_APPLICATION_ERROR(agrifin_constants_pkg.e_loan_exceeds_limit,
            'Loan #' || p_loan_id || ': Requested ' || p_requested || 
            ' RWF exceeds max allowed ' || p_max || ' RWF (50% of harvest value).');
    END raise_loan_exceeds_limit;
END agrifin_exceptions_pkg;
/