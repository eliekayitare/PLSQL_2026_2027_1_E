-- ============================================================================
-- PHASE 3 UPDATED: Triggers Calling Package Functions
-- Student: Abumukiza Leon Christian | ID: 26478
-- Branch: 26478_Abumukiza_Leon_Christian_project
-- ============================================================================

-- BR1: Active Farmer Check (Calls Package Function)
CREATE OR REPLACE TRIGGER trg_check_farmer_active_harvest
BEFORE INSERT ON harvests   
FOR EACH ROW
BEGIN
    IF NOT agrifin_utils_pkg.fn_is_active_farmer(:NEW.farmer_id) THEN
        RAISE_APPLICATION_ERROR(-20001, 'Farmer must be ACTIVE to submit harvests.');
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_check_farmer_active_loan
BEFORE INSERT ON loans
FOR EACH ROW
BEGIN
    IF NOT agrifin_utils_pkg.fn_is_active_farmer(:NEW.farmer_id) THEN
        RAISE_APPLICATION_ERROR(-20001, 'Farmer must be ACTIVE to apply for loans.');
    END IF;
END;
/

-- BR2: Price Deviation Check (Simple Inline Logic - No Complex Benchmark Table Needed)
CREATE OR REPLACE TRIGGER trg_validate_harvest_price
FOR INSERT ON harvests
COMPOUND TRIGGER
    TYPE t_number_by_row IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    TYPE t_flag_by_row IS TABLE OF BOOLEAN INDEX BY PLS_INTEGER;
    g_wfp_average t_number_by_row;
    g_deviation_pct t_number_by_row;
    g_create_alert t_flag_by_row;
    g_row_number PLS_INTEGER := 0;

    BEFORE EACH ROW IS
        v_wfp_avg NUMBER;
        v_dev_pct NUMBER(5,2);
    BEGIN
        g_row_number := g_row_number + 1;
        g_create_alert(g_row_number) := FALSE;

        SELECT AVG(price_rwf)
        INTO v_wfp_avg
        FROM clean_wfp_prices
        WHERE UPPER(TRIM(commodity)) = UPPER(TRIM(:NEW.commodity))
          AND market_name = :NEW.market_name
          AND price_date >= ADD_MONTHS(SYSDATE, -6);

        IF v_wfp_avg IS NOT NULL AND v_wfp_avg > 0 THEN
            v_dev_pct := ABS((:NEW.price_per_kg - v_wfp_avg) / v_wfp_avg) * 100;
            IF v_dev_pct > 20 THEN
                :NEW.status := 'PENDING';
                g_wfp_average(g_row_number) := v_wfp_avg;
                g_deviation_pct(g_row_number) := v_dev_pct;
                g_create_alert(g_row_number) := TRUE;
            END IF;
        END IF;
    END BEFORE EACH ROW;

    AFTER EACH ROW IS
    BEGIN
        IF g_create_alert(g_row_number) THEN
            INSERT INTO price_deviation_alerts
                (harvest_id, submitted_price, wfp_avg_price, deviation_pct)
            VALUES
                (:NEW.harvest_id, :NEW.price_per_kg,
                 g_wfp_average(g_row_number), g_deviation_pct(g_row_number));
        END IF;
    END AFTER EACH ROW;
END;
/

-- BR3: Loan Limit Check (Calls Package Function)
CREATE OR REPLACE TRIGGER trg_enforce_loan_limit
BEFORE INSERT ON loans
FOR EACH ROW
DECLARE
    v_max_loan NUMBER(12,2);
BEGIN
    v_max_loan := agrifin_utils_pkg.fn_calc_max_loan(:NEW.farmer_id);
    IF NVL(v_max_loan, 0) < :NEW.amount_requested THEN
        RAISE_APPLICATION_ERROR(-20002, 
            'Loan exceeds 50% of verified harvest value (' || 
            TO_CHAR(NVL(v_max_loan,0), 'FM999,999,990.00') || ' RWF).');
    END IF;
END;
/

-- BR4: Auto Interest Rate
CREATE OR REPLACE TRIGGER trg_set_interest_rate
BEFORE INSERT ON loans
FOR EACH ROW
DECLARE
    v_score farmers.credit_score%TYPE;
BEGIN
    SELECT credit_score INTO v_score FROM farmers WHERE farmer_id = :NEW.farmer_id;
    :NEW.interest_rate := LEAST(0.08 + ((100 - NVL(v_score, 50)) * 0.0007), 0.15);
EXCEPTION WHEN NO_DATA_FOUND THEN :NEW.interest_rate := 0.08;
END;
/

-- BR5: Audit Trigger (Fixed Syntax from Previous Error)
CREATE OR REPLACE TRIGGER trg_audit_all_changes
AFTER INSERT OR UPDATE OR DELETE ON loans
FOR EACH ROW
DECLARE
    v_action transaction_audit.action%TYPE;
    v_record_id transaction_audit.record_id%TYPE;
    v_old_values transaction_audit.old_values%TYPE;
    v_new_values transaction_audit.new_values%TYPE;
BEGIN
    IF INSERTING THEN
        v_action := 'INSERT';
        v_record_id := :NEW.loan_id;
        v_new_values := 'amount='||:NEW.amount_requested||',status='||:NEW.status;
    ELSIF UPDATING THEN
        v_action := 'UPDATE';
        v_record_id := :NEW.loan_id;
        v_old_values := 'amount='||:OLD.amount_requested||',status='||:OLD.status;
        v_new_values := 'amount='||:NEW.amount_requested||',status='||:NEW.status;
    ELSE
        v_action := 'DELETE';
        v_record_id := :OLD.loan_id;
        v_old_values := 'amount='||:OLD.amount_requested||',status='||:OLD.status;
    END IF;
    
    INSERT INTO transaction_audit
        (table_name, record_id, action, old_values, new_values, changed_by)
    VALUES ('LOANS', v_record_id, v_action, v_old_values, v_new_values,
            SYS_CONTEXT('USERENV','SESSION_USER'));
END;
/

-- BR6: Credit Score Update (Repayment + Default)
CREATE OR REPLACE TRIGGER trg_update_credit_score
AFTER INSERT ON repayments
FOR EACH ROW
DECLARE
    v_farmer_id NUMBER;
    v_total_repaid NUMBER;
    v_approved NUMBER;
    v_current_score NUMBER;
BEGIN
    SELECT l.farmer_id, l.amount_approved, f.credit_score
    INTO v_farmer_id, v_approved, v_current_score
    FROM loans l JOIN farmers f ON l.farmer_id = f.farmer_id
    WHERE l.loan_id = :NEW.loan_id;
    
    SELECT SUM(amount) INTO v_total_repaid FROM repayments WHERE loan_id = :NEW.loan_id;
    
    IF v_total_repaid >= v_approved THEN
        UPDATE farmers SET credit_score = LEAST(v_current_score + 10, 100) WHERE farmer_id = v_farmer_id;
        INSERT INTO credit_scores (farmer_id, previous_score, new_score, change_reason, event_type, event_id)
        VALUES (v_farmer_id, v_current_score, LEAST(v_current_score+10,100), 'Full repayment +10pts', 'REPAYMENT', :NEW.repayment_id);
    END IF;
EXCEPTION WHEN NO_DATA_FOUND THEN NULL;
END;
/

CREATE OR REPLACE TRIGGER trg_default_penalty
AFTER UPDATE OF status ON loans
FOR EACH ROW
WHEN (NEW.status = 'DEFAULTED' AND OLD.status <> 'DEFAULTED')
DECLARE
    v_current_score NUMBER;
BEGIN
    SELECT credit_score INTO v_current_score FROM farmers WHERE farmer_id = :NEW.farmer_id;
    UPDATE farmers SET credit_score = GREATEST(v_current_score - 25, 0) WHERE farmer_id = :NEW.farmer_id;
    INSERT INTO credit_scores (farmer_id, previous_score, new_score, change_reason, event_type, event_id)
    VALUES (:NEW.farmer_id, v_current_score, GREATEST(v_current_score-25,0), 'Loan default -25pts', 'DEFAULT', :NEW.loan_id);
END;
/