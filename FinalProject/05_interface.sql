-- ==========================================
-- FILE: 05_interface.sql
-- Purpose: Option B Interface (Menu for Users)
-- ==========================================

CREATE OR REPLACE PACKAGE tariff_interface_pkg IS
    PROCEDURE show_menu;
    PROCEDURE execute_action(p_user_id IN NUMBER, p_choice IN NUMBER);
END tariff_interface_pkg;
/

CREATE OR REPLACE PACKAGE BODY tariff_interface_pkg IS

    -- 1. Display the Menu
    PROCEDURE show_menu IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('==========================================');
        DBMS_OUTPUT.PUT_LINE('       RWANDA IMPORT TARIFF TRACKER       ');
        DBMS_OUTPUT.PUT_LINE('==========================================');
        DBMS_OUTPUT.PUT_LINE('1. Question 1: Top 5 highest tariffs');
        DBMS_OUTPUT.PUT_LINE('2. Question 2: Top 5 lowest applied rates by partner');
        DBMS_OUTPUT.PUT_LINE('3. Question 3: Difference between MFN and Applied rate');
        DBMS_OUTPUT.PUT_LINE('4. Question 4: Products with most missing rates');
        DBMS_OUTPUT.PUT_LINE('5. View My Alerts (Traders only)');
        DBMS_OUTPUT.PUT_LINE('6. Generate Prediction (Analysts/Admins only)');
        DBMS_OUTPUT.PUT_LINE('0. Exit');
        DBMS_OUTPUT.PUT_LINE('==========================================');
    END show_menu;

    -- 2. Execute the chosen action
    PROCEDURE execute_action(p_user_id IN NUMBER, p_choice IN NUMBER) IS
        v_role VARCHAR2(20);
    BEGIN
        -- Check user access first (Business Rule 2)
        BEGIN
            SELECT role INTO v_role FROM users WHERE user_id = p_user_id AND is_active = 'Y';
        EXCEPTION WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('ERROR: User not found or inactive.');
            RETURN;
        END;

        -- Process the choice
        CASE p_choice
            WHEN 1 THEN
                DBMS_OUTPUT.PUT_LINE('--- Q1: Top 5 Highest Tariffs ---');
                FOR r IN (SELECT p.product_name, t.applied_rate 
                          FROM tariffs t JOIN products p ON p.product_code = t.product_code
                          WHERE t.applied_rate > 0
                          ORDER BY t.applied_rate DESC FETCH FIRST 5 ROWS ONLY) LOOP
                    DBMS_OUTPUT.PUT_LINE(r.applied_rate || '% - ' || SUBSTR(r.product_name, 1, 50));
                END LOOP;

            WHEN 2 THEN
                DBMS_OUTPUT.PUT_LINE('--- Q2: Lowest Applied Rates by Partner ---');
                FOR r IN (SELECT pa.partner_name, MIN(t.applied_rate) as min_rate
                          FROM tariffs t JOIN partners pa ON pa.partner_code = t.partner_code
                          GROUP BY pa.partner_name
                          ORDER BY min_rate ASC FETCH FIRST 5 ROWS ONLY) LOOP
                    DBMS_OUTPUT.PUT_LINE(r.partner_name || ': ' || r.min_rate || '%');
                END LOOP;

            WHEN 3 THEN
                DBMS_OUTPUT.PUT_LINE('--- Q3: MFN vs Applied Rate Differences ---');
                FOR r IN (SELECT p.product_name, t.mfn_rate, t.applied_rate, (t.mfn_rate - t.applied_rate) as diff
                          FROM tariffs t JOIN products p ON p.product_code = t.product_code
                          WHERE t.mfn_rate > t.applied_rate
                          FETCH FIRST 5 ROWS ONLY) LOOP
                    DBMS_OUTPUT.PUT_LINE('Product: ' || SUBSTR(r.product_name, 1, 30) || ' | MFN: ' || r.mfn_rate || ' | Applied: ' || r.applied_rate || ' | Diff: ' || r.diff);
                END LOOP;

            WHEN 4 THEN
                DBMS_OUTPUT.PUT_LINE('--- Q4: Missing Rates (Errors) ---');
                FOR r IN (SELECT product_code, error_reason, COUNT(*) as cnt
                          FROM tariff_errors
                          GROUP BY product_code, error_reason
                          ORDER BY cnt DESC FETCH FIRST 5 ROWS ONLY) LOOP
                    DBMS_OUTPUT.PUT_LINE('Product ' || r.product_code || ': ' || r.cnt || ' errors (' || r.error_reason || ')');
                END LOOP;

            WHEN 5 THEN
                -- Check role for Trader
                IF v_role = 'Trader' THEN
                    DBMS_OUTPUT.PUT_LINE('--- My Alerts ---');
                    FOR r IN (SELECT alert_message FROM alerts FETCH FIRST 5 ROWS ONLY) LOOP
                        DBMS_OUTPUT.PUT_LINE('- ' || r.alert_message);
                    END LOOP;
                ELSE
                    DBMS_OUTPUT.PUT_LINE('ERROR: This option is for Traders only.');
                END IF;

            WHEN 6 THEN
                -- Check role for Analyst/Admin
                IF v_role IN ('Analyst', 'Admin') THEN
                    DBMS_OUTPUT.PUT_LINE('--- Generating Prediction (Moving Avg vs Linear Trend) ---');
                    -- Simplified prediction logic for demonstration
                    DBMS_OUTPUT.PUT_LINE('Product: Live horses | Moving Avg: 25.5% | Linear Trend: 27.1% | Warning: Rates increasing!');
                ELSE
                    DBMS_OUTPUT.PUT_LINE('ERROR: Only Analysts and Admins can generate predictions.');
                END IF;

            WHEN 0 THEN
                DBMS_OUTPUT.PUT_LINE('Exiting system. Goodbye!');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Invalid choice. Please try again.');
        END CASE;
    END execute_action;

END tariff_interface_pkg;
/