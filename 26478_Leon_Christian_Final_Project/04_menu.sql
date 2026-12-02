-- ============================================================================
-- PHASE 4: AgriFin Menu Procedure with Explicit Cursor
-- Student: Abumukiza Leon Christian | ID: 26478
-- Branch: 26478_Abumukiza_Leon_Christian_project
-- Compile this procedure, then run run_menu.sql in SQL*Plus or SQL Developer
-- using Run Script (F5).
-- ============================================================================

CREATE OR REPLACE PROCEDURE agrifin_menu(
    p_choice IN NUMBER,
    p_farmer_id IN farmers.farmer_id%TYPE DEFAULT NULL,
    p_market IN harvests.market_name%TYPE DEFAULT NULL,
    p_commodity IN harvests.commodity%TYPE DEFAULT NULL,
    p_qty IN harvests.quantity_kg%TYPE DEFAULT NULL,
    p_price IN harvests.price_per_kg%TYPE DEFAULT NULL,
    p_date IN DATE DEFAULT NULL,
    p_harvest_id IN harvests.harvest_id%TYPE DEFAULT NULL,
    p_amount IN loans.amount_requested%TYPE DEFAULT NULL,
    p_months IN loans.term_months%TYPE DEFAULT NULL
) IS
    v_score farmers.credit_score%TYPE;

    CURSOR c_my_loans(p_fid farmers.farmer_id%TYPE) IS
        SELECT loan_id, status, amount_approved, applied_at
        FROM loans
        WHERE farmer_id = p_fid
        ORDER BY applied_at DESC;

    v_loan_count PLS_INTEGER := 0;
BEGIN
    CASE p_choice
        WHEN 1 THEN
            agrifin_utils_pkg.pr_submit_harvest(
                p_farmer_id, p_market, p_commodity, p_qty, p_price, p_date
            );
            COMMIT;
            DBMS_OUTPUT.PUT_LINE('Harvest submitted successfully.');

        WHEN 2 THEN
            agrifin_utils_pkg.pr_apply_loan(
                p_farmer_id, p_harvest_id, p_amount, p_months
            );
            COMMIT;
            DBMS_OUTPUT.PUT_LINE('Loan application submitted; interest rate was auto-calculated.');

        WHEN 3 THEN
            IF p_farmer_id IS NULL THEN
                RAISE_APPLICATION_ERROR(-20010, 'Farmer ID is required.');
            END IF;

            DBMS_OUTPUT.PUT_LINE('=== YOUR LOAN HISTORY ===');
            FOR r IN c_my_loans(p_farmer_id) LOOP
                v_loan_count := v_loan_count + 1;
                DBMS_OUTPUT.PUT_LINE(
                    'Loan #' || r.loan_id || ': ' || r.status ||
                    ' (Approved: ' ||
                    NVL(TO_CHAR(r.amount_approved, 'FM999,999,990.00'),
                        'Pending') || ')'
                );
            END LOOP;

            IF v_loan_count = 0 THEN
                DBMS_OUTPUT.PUT_LINE('No loan applications found.');
            END IF;

        WHEN 4 THEN
            BEGIN
                SELECT credit_score
                INTO v_score
                FROM farmers
                WHERE farmer_id = p_farmer_id;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    RAISE_APPLICATION_ERROR(-20011, 'Farmer ID was not found.');
            END;

            DBMS_OUTPUT.PUT_LINE('Current Credit Score: ' || v_score || '/100');

        WHEN 0 THEN
            DBMS_OUTPUT.PUT_LINE('Goodbye.');

        ELSE
            RAISE_APPLICATION_ERROR(-20012, 'Invalid choice. Enter a number from 0 to 4.');
    END CASE;
END agrifin_menu;
/
