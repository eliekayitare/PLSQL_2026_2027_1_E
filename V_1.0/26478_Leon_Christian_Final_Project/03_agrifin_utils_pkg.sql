-- ============================================================================
-- PHASE 3: AgriFin Utilities Package (Functions + Procedures)
-- Student: Abumukiza Leon Christian | ID: 26478
-- Branch: 26478_Abumukiza_Leon_Christian_project
-- ============================================================================

CREATE OR REPLACE PACKAGE agrifin_utils_pkg IS
    e_farmer_not_active EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_farmer_not_active, -20001);

    e_loan_limit_exceeded EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_loan_limit_exceeded, -20002);

    e_harvest_not_verified EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_harvest_not_verified, -20003);

    -- FUNCTION: Check if farmer is ACTIVE (Used by triggers & procedures)
    FUNCTION fn_is_active_farmer(p_farmer_id NUMBER) RETURN BOOLEAN;
    
    -- FUNCTION: Calculate max loan amount (50% of verified harvests)
    FUNCTION fn_calc_max_loan(p_farmer_id NUMBER) RETURN NUMBER;
    
    -- PROCEDURE: Submit harvest with validation logic
    PROCEDURE pr_submit_harvest(
        p_farmer_id NUMBER, 
        p_market VARCHAR2, 
        p_commodity VARCHAR2,
        p_qty NUMBER, 
        p_price NUMBER,
        p_harvest_date DATE DEFAULT NULL
    );

    -- PROCEDURE: Apply for a loan against the farmer's verified harvest
    PROCEDURE pr_apply_loan(
        p_farmer_id NUMBER,
        p_harvest_id NUMBER,
        p_amount NUMBER,
        p_months NUMBER
    );
END agrifin_utils_pkg;
/

CREATE OR REPLACE PACKAGE BODY agrifin_utils_pkg IS
    
    FUNCTION fn_is_active_farmer(p_farmer_id NUMBER) RETURN BOOLEAN IS
        v_status farmers.status%TYPE;
    BEGIN
        SELECT status INTO v_status FROM farmers WHERE farmer_id = p_farmer_id;
        IF v_status = 'ACTIVE' THEN
            RETURN TRUE;
        END IF;
        RETURN FALSE;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN FALSE;
    END fn_is_active_farmer;

    FUNCTION fn_calc_max_loan(p_farmer_id NUMBER) RETURN NUMBER IS
        v_max NUMBER(12,2);
    BEGIN
        SELECT SUM(quantity_kg * price_per_kg) * 0.50 INTO v_max
        FROM harvests WHERE farmer_id = p_farmer_id AND status = 'VERIFIED';
        RETURN NVL(v_max, 0);
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 0;
    END fn_calc_max_loan;

    PROCEDURE pr_submit_harvest(
        p_farmer_id NUMBER, 
        p_market VARCHAR2, 
        p_commodity VARCHAR2,
        p_qty NUMBER, 
        p_price NUMBER,
        p_harvest_date DATE
    ) IS
    BEGIN
        IF NOT fn_is_active_farmer(p_farmer_id) THEN
            RAISE_APPLICATION_ERROR(-20001, 'Farmer must be ACTIVE to submit harvests.');
        END IF;
        
        INSERT INTO harvests (farmer_id, market_name, commodity, quantity_kg, price_per_kg, harvest_date)
        VALUES (p_farmer_id, p_market, p_commodity, p_qty, p_price, NVL(p_harvest_date, SYSDATE));
    END pr_submit_harvest;

    PROCEDURE pr_apply_loan(
        p_farmer_id NUMBER,
        p_harvest_id NUMBER,
        p_amount NUMBER,
        p_months NUMBER
    ) IS
        v_harvest_status harvests.status%TYPE;
        v_max_loan NUMBER(12,2);
    BEGIN
        IF NOT fn_is_active_farmer(p_farmer_id) THEN
            RAISE_APPLICATION_ERROR(-20001, 'Farmer must be ACTIVE to apply for loans.');
        END IF;

        BEGIN
            SELECT status
            INTO v_harvest_status
            FROM harvests
            WHERE harvest_id = p_harvest_id
              AND farmer_id = p_farmer_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20003, 'The selected harvest does not belong to this farmer.');
        END;

        IF v_harvest_status <> 'VERIFIED' THEN
            RAISE_APPLICATION_ERROR(-20003, 'A loan can only be linked to a VERIFIED harvest.');
        END IF;

        IF p_amount IS NULL OR p_amount <= 0 THEN
            RAISE_APPLICATION_ERROR(-20004, 'Requested loan amount must be greater than zero.');
        END IF;

        IF p_months IS NULL OR p_months NOT BETWEEN 1 AND 24 THEN
            RAISE_APPLICATION_ERROR(-20005, 'Loan term must be between 1 and 24 months.');
        END IF;

        v_max_loan := fn_calc_max_loan(p_farmer_id);
        IF p_amount > v_max_loan THEN
            RAISE_APPLICATION_ERROR(
                -20002,
                'Loan amount exceeds 50% of verified harvest value (' ||
                TO_CHAR(v_max_loan, 'FM999,999,990.00') || ' RWF).'
            );
        END IF;

        INSERT INTO loans (farmer_id, harvest_id, amount_requested, term_months)
        VALUES (p_farmer_id, p_harvest_id, p_amount, p_months);
    END pr_apply_loan;

END agrifin_utils_pkg;
/