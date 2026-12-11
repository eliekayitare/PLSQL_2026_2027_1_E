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
    PROCEDURE create_repayment_schedule(p_loan_id IN NUMBER) IS
        l_amount loans.amount%TYPE;
        l_interest_rate loans.interest_rate%TYPE;
        l_term loans.repayment_term_months%TYPE;
        l_total_due NUMBER(14,2);
        l_regular_amount NUMBER(12,2);
    BEGIN
        SELECT amount, interest_rate, repayment_term_months
        INTO l_amount, l_interest_rate, l_term
        FROM loans
        WHERE loan_id = p_loan_id
        FOR UPDATE;

        l_total_due := ROUND(l_amount * (1 + l_interest_rate / 100), 2);
        l_regular_amount := ROUND(l_total_due / l_term, 2);

        FOR installment_number IN 1 .. l_term LOOP
            INSERT INTO loan_repayment_schedules (
                loan_id,
                installment_number,
                due_date,
                expected_amount
            )
            VALUES (
                p_loan_id,
                installment_number,
                ADD_MONTHS(TRUNC(SYSDATE), installment_number),
                CASE
                    WHEN installment_number = l_term THEN
                        l_total_due - (l_regular_amount * (l_term - 1))
                    ELSE l_regular_amount
                END
            );
        END LOOP;
    END create_repayment_schedule;

    PROCEDURE allocate_repayment(
        p_loan_id      IN NUMBER,
        p_repayment_id IN NUMBER,
        p_amount_paid  IN NUMBER
    ) IS
        l_remaining_amount NUMBER(12,2) := p_amount_paid;
        l_allocated_amount NUMBER(12,2);
        l_already_paid NUMBER(12,2);
        l_available_amount NUMBER(12,2);
    BEGIN
        FOR installment IN (
            SELECT schedule_id, expected_amount
            FROM loan_repayment_schedules
            WHERE loan_id = p_loan_id
            ORDER BY installment_number
            FOR UPDATE
        ) LOOP
            EXIT WHEN l_remaining_amount <= 0;

            SELECT NVL(SUM(amount_allocated), 0)
            INTO l_already_paid
            FROM loan_repayment_allocations
            WHERE schedule_id = installment.schedule_id;

            l_available_amount := installment.expected_amount - l_already_paid;
            IF l_available_amount > 0 THEN
                l_allocated_amount := LEAST(
                    l_remaining_amount,
                    l_available_amount
                );
                INSERT INTO loan_repayment_allocations (
                    repayment_id, schedule_id, amount_allocated
                )
                VALUES (
                    p_repayment_id,
                    installment.schedule_id,
                    l_allocated_amount
                );
                l_remaining_amount := l_remaining_amount - l_allocated_amount;
            END IF;
        END LOOP;

        IF l_remaining_amount > 0 THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Repayment cannot exceed the remaining scheduled balance.'
            );
        END IF;
    END allocate_repayment;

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

        create_repayment_schedule(p_loan_id);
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
        l_farmer_id loans.farmer_id%TYPE;
        l_schedule_count PLS_INTEGER;
        l_outstanding_amount NUMBER(14,2);
        l_credit_score NUMBER;
        l_interest_rate NUMBER;
        l_on_time_count NUMBER;
        l_late_count NUMBER;
        l_default_count NUMBER;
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

        SELECT COUNT(*)
        INTO l_schedule_count
        FROM loan_repayment_schedules
        WHERE loan_id = p_loan_id;
        IF l_schedule_count = 0 THEN
            create_repayment_schedule(p_loan_id);
        END IF;

        SELECT NVL(SUM(
            s.expected_amount - NVL((
                SELECT SUM(a.amount_allocated)
                FROM loan_repayment_allocations a
                WHERE a.schedule_id = s.schedule_id
            ), 0)
        ), 0)
        INTO l_outstanding_amount
        FROM loan_repayment_schedules s
        WHERE s.loan_id = p_loan_id;

        IF p_amount_paid > l_outstanding_amount THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Payment exceeds the remaining scheduled loan balance.'
            );
        END IF;

        INSERT INTO repayments (loan_id, amount_paid, payment_date)
        VALUES (p_loan_id, p_amount_paid, p_payment_date)
        RETURNING repayment_id INTO p_repayment_id;

        allocate_repayment(p_loan_id, p_repayment_id, p_amount_paid);

        SELECT farmer_id
        INTO l_farmer_id
        FROM loans
        WHERE loan_id = p_loan_id;
        agrifin_utils_pkg.get_credit_profile(
            l_farmer_id,
            l_credit_score,
            l_interest_rate,
            l_on_time_count,
            l_late_count,
            l_default_count
        );
        INSERT INTO farmer_credit_score_history (
            farmer_id, credit_score, reason, loan_id, repayment_id
        )
        VALUES (
            l_farmer_id,
            l_credit_score,
            'Credit profile recalculated after repayment',
            p_loan_id,
            p_repayment_id
        );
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
