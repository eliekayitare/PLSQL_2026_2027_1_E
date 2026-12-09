CREATE OR REPLACE PACKAGE agrifin_demo_pkg AUTHID DEFINER AS
    PROCEDURE run_demo_menu;

    PROCEDURE test_br1_farmer_status(p_farmer_id IN NUMBER);

    PROCEDURE test_br2_harvest_price(
        p_listing_price       IN NUMBER,
        p_wfp_benchmark_price IN NUMBER
    );

    PROCEDURE test_br3_loan_cap(
        p_farmer_id        IN NUMBER,
        p_requested_amount IN NUMBER
    );

    PROCEDURE test_br4_interest_rate(p_proposed_rate IN NUMBER);
END agrifin_demo_pkg;
/

CREATE OR REPLACE PACKAGE BODY agrifin_demo_pkg AS
    PROCEDURE run_demo_menu IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('==========================================');
        DBMS_OUTPUT.PUT_LINE('       AGRIFIN PL/SQL RULE DEMO');
        DBMS_OUTPUT.PUT_LINE('==========================================');
        DBMS_OUTPUT.PUT_LINE('1. Check farmer status (BR1)');
        DBMS_OUTPUT.PUT_LINE('2. Validate harvest price (BR2)');
        DBMS_OUTPUT.PUT_LINE('3. Check loan cap (BR3)');
        DBMS_OUTPUT.PUT_LINE('4. Validate interest rate (BR4)');
        DBMS_OUTPUT.PUT_LINE('0. Exit');
        DBMS_OUTPUT.PUT_LINE('Choose an option at the SQL*Plus prompt.');
    END run_demo_menu;

    PROCEDURE test_br1_farmer_status(p_farmer_id IN NUMBER) IS
    BEGIN
        agrifin_auth_pkg.validate_farmer_active(p_farmer_id);
        DBMS_OUTPUT.PUT_LINE(
            'BR1 passed: farmer ' || p_farmer_id || ' is ACTIVE.'
        );
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE IN (-20001, -20002) THEN
                DBMS_OUTPUT.PUT_LINE('BR1 rejected: ' || SQLERRM);
            ELSE
                RAISE;
            END IF;
    END test_br1_farmer_status;

    PROCEDURE test_br2_harvest_price(
        p_listing_price       IN NUMBER,
        p_wfp_benchmark_price IN NUMBER
    ) IS
    BEGIN
        agrifin_utils_pkg.validate_harvest_price(
            p_listing_price,
            p_wfp_benchmark_price
        );
        DBMS_OUTPUT.PUT_LINE(
            'BR2 passed: listing price is within the allowed benchmark range.'
        );
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE IN (-20003, -20004) THEN
                DBMS_OUTPUT.PUT_LINE('BR2 rejected: ' || SQLERRM);
            ELSE
                RAISE;
            END IF;
    END test_br2_harvest_price;

    PROCEDURE test_br3_loan_cap(
        p_farmer_id        IN NUMBER,
        p_requested_amount IN NUMBER
    ) IS
    BEGIN
        agrifin_utils_pkg.validate_loan_request(
            p_farmer_id,
            p_requested_amount
        );
        DBMS_OUTPUT.PUT_LINE(
            'BR3 passed: requested amount is within the calculated loan cap.'
        );
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE IN (-20002, -20005, -20006) THEN
                DBMS_OUTPUT.PUT_LINE('BR3 rejected: ' || SQLERRM);
            ELSE
                RAISE;
            END IF;
    END test_br3_loan_cap;

    PROCEDURE test_br4_interest_rate(p_proposed_rate IN NUMBER) IS
    BEGIN
        agrifin_utils_pkg.validate_interest_rate(p_proposed_rate);
        DBMS_OUTPUT.PUT_LINE(
            'BR4 passed: proposed rate is within the 15 percent ceiling.'
        );
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20007 THEN
                DBMS_OUTPUT.PUT_LINE('BR4 rejected: ' || SQLERRM);
            ELSE
                RAISE;
            END IF;
    END test_br4_interest_rate;
END agrifin_demo_pkg;
/
