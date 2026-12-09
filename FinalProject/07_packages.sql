-- ===========================================
-- PACKAGE: pkg_agri_subsidy
-- Purpose: Secure business logic and access control
-- ===========================================
CREATE OR REPLACE PACKAGE pkg_agri_subsidy IS
    PROCEDURE pr_distribute_fertilizer(
        p_officer_id IN NUMBER,
        p_farmer_id IN NUMBER,
        p_input_id IN NUMBER,
        p_quantity IN NUMBER,
        p_message OUT VARCHAR2
    );
END pkg_agri_subsidy;
/

CREATE OR REPLACE PACKAGE BODY pkg_agri_subsidy IS

    -- Private function to check if officer is active
    FUNCTION fn_is_officer_active(p_officer_id NUMBER) RETURN BOOLEAN IS
        v_status officers.status%TYPE;
    BEGIN
        SELECT status INTO v_status FROM officers WHERE officer_id = p_officer_id;
        IF v_status = 'Active' THEN
            RETURN TRUE;
        ELSE
            RETURN FALSE;
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN FALSE; -- Officer doesn't exist
    END fn_is_officer_active;

    -- Main procedure to distribute fertilizer
    PROCEDURE pr_distribute_fertilizer(
        p_officer_id IN NUMBER,
        p_farmer_id IN NUMBER,
        p_input_id IN NUMBER,
        p_quantity IN NUMBER,
        p_message OUT VARCHAR2
    ) IS
    BEGIN
        -- 1. ACCESS CONTROL: Check if officer is active
        IF NOT fn_is_officer_active(p_officer_id) THEN
            RAISE_APPLICATION_ERROR(-20005, 'ACCESS DENIED: Officer account is inactive or does not exist.');
        END IF;

        -- 2. BUSINESS LOGIC: Insert the distribution
        -- (Note: This will also fire the Anti-Fraud trigger we created earlier!)
        INSERT INTO distributions (distribution_id, farmer_id, officer_id, input_id, quantity_given)
        VALUES (seq_distribution.NEXTVAL, p_farmer_id, p_officer_id, p_input_id, p_quantity);

        p_message := 'Success: Distributed ' || p_quantity || ' bags.';

    EXCEPTION
        WHEN OTHERS THEN
            -- This catches the error from the trigger if the quota is exceeded
            p_message := 'ERROR: ' || SQLERRM;
    END pr_distribute_fertilizer;

END pkg_agri_subsidy;
/



