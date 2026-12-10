CREATE OR REPLACE PACKAGE agrifin_workflow_pkg AUTHID DEFINER AS
    PROCEDURE review_loan(
        p_loan_id  IN NUMBER,
        p_decision IN VARCHAR2,
        p_notes    IN VARCHAR2 DEFAULT NULL
    );

    PROCEDURE disburse_loan(p_loan_id IN NUMBER);

    PROCEDURE verify_harvest(
        p_harvest_id IN NUMBER,
        p_decision   IN VARCHAR2,
        p_notes      IN VARCHAR2 DEFAULT NULL
    );

    PROCEDURE record_repayment(
        p_loan_id      IN NUMBER,
        p_amount_paid  IN NUMBER,
        p_payment_date IN DATE,
        p_repayment_id OUT NUMBER
    );

    PROCEDURE record_harvest_sale(
        p_harvest_id IN NUMBER,
        p_quantity_kg IN NUMBER,
        p_price_per_kg IN NUMBER,
        p_sale_id OUT NUMBER
    );
END agrifin_workflow_pkg;
/

CREATE OR REPLACE PACKAGE BODY agrifin_workflow_pkg AS
    FUNCTION current_username RETURN VARCHAR2 IS
        l_username app_users.username%TYPE;
    BEGIN
        SELECT username
        INTO l_username
        FROM app_users
        WHERE app_user_id = agrifin_auth_pkg.get_current_user_id;

        RETURN l_username;
    END current_username;

    PROCEDURE review_loan(
        p_loan_id  IN NUMBER,
        p_decision IN VARCHAR2,
        p_notes    IN VARCHAR2 DEFAULT NULL
    ) IS
        l_status loans.status%TYPE;
        l_reviewer app_users.username%TYPE;
    BEGIN
        agrifin_auth_pkg.require_role('MARKET_OFFICER');

        IF p_decision IS NULL
            OR UPPER(p_decision) NOT IN ('APPROVED', 'REJECTED')
            OR LENGTH(p_notes) > 1000
        THEN
            agrifin_exceptions_pkg.raise_error(-20009, 'Invalid loan decision.');
        END IF;

        SELECT status
        INTO l_status
        FROM loans
        WHERE loan_id = p_loan_id
        FOR UPDATE;

        IF l_status <> 'PENDING' THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Only a pending loan can be reviewed.'
            );
        END IF;

        l_reviewer := current_username;
        UPDATE loans
        SET status = UPPER(p_decision),
            approved_at = CASE
                WHEN UPPER(p_decision) = 'APPROVED' THEN SYSTIMESTAMP
                ELSE NULL
            END,
            reviewed_by = l_reviewer,
            reviewed_at = SYSTIMESTAMP,
            review_notes = p_notes
        WHERE loan_id = p_loan_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            agrifin_exceptions_pkg.raise_error(-20009, 'Loan was not found.');
    END review_loan;

    PROCEDURE disburse_loan(p_loan_id IN NUMBER) IS
        l_status loans.status%TYPE;
    BEGIN
        agrifin_auth_pkg.require_role('SYSTEM_ADMIN');

        SELECT status
        INTO l_status
        FROM loans
        WHERE loan_id = p_loan_id
        FOR UPDATE;

        IF l_status <> 'APPROVED' THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Only an approved loan can be disbursed.'
            );
        END IF;

        UPDATE loans
        SET status = 'DISBURSED',
            disbursed_at = SYSTIMESTAMP
        WHERE loan_id = p_loan_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            agrifin_exceptions_pkg.raise_error(-20009, 'Loan was not found.');
    END disburse_loan;

    PROCEDURE verify_harvest(
        p_harvest_id IN NUMBER,
        p_decision   IN VARCHAR2,
        p_notes      IN VARCHAR2 DEFAULT NULL
    ) IS
        l_status harvests.verification_status%TYPE;
        l_reviewer app_users.username%TYPE;
    BEGIN
        agrifin_auth_pkg.require_role('MARKET_OFFICER');

        IF p_decision IS NULL
            OR UPPER(p_decision) NOT IN ('VERIFIED', 'REJECTED')
            OR LENGTH(p_notes) > 1000
        THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Invalid harvest verification decision.'
            );
        END IF;

        SELECT verification_status
        INTO l_status
        FROM harvests
        WHERE harvest_id = p_harvest_id
        FOR UPDATE;

        IF l_status <> 'PENDING' THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Only a pending harvest can be verified.'
            );
        END IF;

        l_reviewer := current_username;
        UPDATE harvests
        SET verification_status = UPPER(p_decision),
            verified_by = l_reviewer,
            verified_at = SYSTIMESTAMP,
            review_notes = p_notes
        WHERE harvest_id = p_harvest_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Harvest was not found.'
            );
    END verify_harvest;

    PROCEDURE record_repayment(
        p_loan_id      IN NUMBER,
        p_amount_paid  IN NUMBER,
        p_payment_date IN DATE,
        p_repayment_id OUT NUMBER
    ) IS
        l_status loans.status%TYPE;
    BEGIN
        IF NOT agrifin_auth_pkg.has_role('MARKET_OFFICER')
           AND NOT agrifin_auth_pkg.has_role('SYSTEM_ADMIN')
        THEN
            agrifin_exceptions_pkg.raise_error(-20009);
        END IF;

        IF p_amount_paid IS NULL OR p_amount_paid <= 0
            OR p_payment_date IS NULL
            OR p_payment_date > TRUNC(SYSDATE)
        THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'A positive payment amount and a non-future payment date are required.'
            );
        END IF;

        SELECT status
        INTO l_status
        FROM loans
        WHERE loan_id = p_loan_id
        FOR UPDATE;

        IF l_status <> 'DISBURSED' THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Payments can only be recorded against a disbursed loan.'
            );
        END IF;

        INSERT INTO repayments (loan_id, amount_paid, payment_date)
        VALUES (p_loan_id, p_amount_paid, p_payment_date)
        RETURNING repayment_id INTO p_repayment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            agrifin_exceptions_pkg.raise_error(-20009, 'Loan was not found.');
    END record_repayment;

    PROCEDURE record_harvest_sale(
        p_harvest_id IN NUMBER,
        p_quantity_kg IN NUMBER,
        p_price_per_kg IN NUMBER,
        p_sale_id OUT NUMBER
    ) IS
        l_farmer_id harvests.farmer_id%TYPE;
        l_harvest_quantity harvests.quantity_kg%TYPE;
        l_verification_status harvests.verification_status%TYPE;
        l_quantity_sold NUMBER;
    BEGIN
        agrifin_auth_pkg.require_role('FARMER');
        IF p_quantity_kg IS NULL OR p_quantity_kg <= 0
           OR p_price_per_kg IS NULL OR p_price_per_kg <= 0
        THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Sale quantity and price per kg must be greater than zero.'
            );
        END IF;

        SELECT farmer_id, quantity_kg, verification_status
        INTO l_farmer_id, l_harvest_quantity, l_verification_status
        FROM harvests
        WHERE harvest_id = p_harvest_id
        FOR UPDATE;

        agrifin_auth_pkg.require_farmer_access(l_farmer_id);
        IF l_verification_status <> 'VERIFIED' THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Only a verified harvest can have a sale recorded.'
            );
        END IF;

        SELECT NVL(SUM(quantity_kg), 0)
        INTO l_quantity_sold
        FROM harvest_sales
        WHERE harvest_id = p_harvest_id;

        IF l_quantity_sold + p_quantity_kg > l_harvest_quantity THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Recorded sales cannot exceed the remaining harvest inventory.'
            );
        END IF;

        INSERT INTO harvest_sales (
            harvest_id, quantity_kg, price_per_kg, gross_amount_rwf
        )
        VALUES (
            p_harvest_id,
            p_quantity_kg,
            p_price_per_kg,
            ROUND(p_quantity_kg * p_price_per_kg, 2)
        )
        RETURNING sale_id INTO p_sale_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            agrifin_exceptions_pkg.raise_error(-20009, 'Harvest was not found.');
    END record_harvest_sale;
END agrifin_workflow_pkg;
/
