SET SERVEROUTPUT ON

DECLARE
    PROCEDURE expect_error(
        p_expected_code IN NUMBER,
        p_test_name     IN VARCHAR2,
        p_test_case     IN PLS_INTEGER
    ) IS
    BEGIN
        CASE p_test_case
            WHEN 1 THEN
                agrifin_utils_pkg.validate_harvest_price(79.99, 100);
            WHEN 2 THEN
                agrifin_utils_pkg.validate_harvest_price(120.01, 100);
            WHEN 3 THEN
                agrifin_utils_pkg.validate_harvest_price(100, NULL);
            WHEN 4 THEN
                agrifin_utils_pkg.validate_interest_rate(15.01);
            WHEN 5 THEN
                agrifin_utils_pkg.validate_loan_request(-1, 1);
        END CASE;

        RAISE_APPLICATION_ERROR(
            -20998,
            'Expected error was not raised for test: ' || p_test_name
        );
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE <> p_expected_code THEN
                RAISE;
            END IF;
    END expect_error;
BEGIN
    agrifin_utils_pkg.validate_harvest_price(80, 100);
    agrifin_utils_pkg.validate_harvest_price(120, 100);
    agrifin_utils_pkg.validate_interest_rate(15);

    expect_error(-20003, 'price below lower bound', 1);
    expect_error(-20003, 'price above upper bound', 2);
    expect_error(-20004, 'missing benchmark', 3);
    expect_error(-20007, 'interest rate above cap', 4);
    expect_error(-20002, 'unknown farmer', 5);

    DBMS_OUTPUT.PUT_LINE('Business-rule validator tests passed.');
END;
/
