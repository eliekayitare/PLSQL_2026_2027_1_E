-- ============================================================================
-- PHASE 4: Business Rule Triggers (Enforces BR1-BR6)
-- Student: Abumukiza Leon Christian | ID: 26478
-- Branch: 26478_Abumukiza_Leon_Christian_project
-- NOTE: Calls agrifin_validation_fns + agrifin_exceptions_pkg
--       No COMMIT/ROLLBACK in triggers; DML is limited to audit and score history.
-- ============================================================================

-- BR1: Only ACTIVE farmers can apply for loans or list harvests
CREATE OR REPLACE TRIGGER trg_check_farmer_active
BEFORE INSERT ON harvests
FOR EACH ROW
DECLARE
    v_is_active BOOLEAN;
BEGIN
    v_is_active := agrifin_validation_fns.fn_is_active_farmer(:NEW.farmer_id);
    
    IF NOT v_is_active THEN
        agrifin_exceptions_pkg.raise_inactive_farmer(:NEW.farmer_id);
    END IF;
END trg_check_farmer_active;
/

CREATE OR REPLACE TRIGGER trg_check_farmer_active_loans
BEFORE INSERT ON loans
FOR EACH ROW
DECLARE
    v_is_active BOOLEAN;
BEGIN
    v_is_active := agrifin_validation_fns.fn_is_active_farmer(:NEW.farmer_id);
    
    IF NOT v_is_active THEN
        agrifin_exceptions_pkg.raise_inactive_farmer(:NEW.farmer_id);
    END IF;
END trg_check_farmer_active_loans;
/

-- BR2: Out-of-range harvests remain pending for officer review.
CREATE OR REPLACE TRIGGER trg_validate_harvest_price
BEFORE INSERT ON harvests
FOR EACH ROW
DECLARE
    v_benchmark_price clean_wfp_prices.price_rwf%TYPE;
    v_deviation_pct   NUMBER(5,2);
BEGIN
    v_benchmark_price := agrifin_validation_fns.fn_get_benchmark_price(
        :NEW.market_id,
        :NEW.commodity_id
    );

    IF v_benchmark_price > 0 THEN
        v_deviation_pct :=
            ABS((:NEW.price_per_kg - v_benchmark_price) / v_benchmark_price) * 100;

        IF v_deviation_pct >
           (agrifin_constants_pkg.c_price_deviation_pct * 100) THEN
            :NEW.status := 'PENDING';
        END IF;
    END IF;
END trg_validate_harvest_price;
/

CREATE OR REPLACE TRIGGER trg_log_price_deviation
AFTER INSERT ON harvests
FOR EACH ROW
DECLARE
    v_benchmark_price clean_wfp_prices.price_rwf%TYPE;
    v_deviation_pct   NUMBER(5,2);
BEGIN
    v_benchmark_price := agrifin_validation_fns.fn_get_benchmark_price(
        :NEW.market_id,
        :NEW.commodity_id
    );

    IF v_benchmark_price > 0 THEN
        v_deviation_pct :=
            ABS((:NEW.price_per_kg - v_benchmark_price) / v_benchmark_price) * 100;

        IF v_deviation_pct >
           (agrifin_constants_pkg.c_price_deviation_pct * 100) THEN
            INSERT INTO price_deviation_alerts (
                harvest_id,
                submitted_price,
                benchmark_price,
                deviation_pct
            ) VALUES (
                :NEW.harvest_id,
                :NEW.price_per_kg,
                v_benchmark_price,
                v_deviation_pct
            );
        END IF;
    END IF;
END trg_log_price_deviation;
/

-- BR3: Loan ≤ 50% of last 2 seasons' harvest value
CREATE OR REPLACE TRIGGER trg_enforce_loan_limit
BEFORE INSERT ON loans
FOR EACH ROW
DECLARE
    v_max_loan NUMBER(12,2);
BEGIN
    v_max_loan := agrifin_validation_fns.fn_calc_max_loan(:NEW.farmer_id);
    
    -- Reject if requested amount exceeds calculated max
    IF :NEW.amount_requested > v_max_loan THEN
        agrifin_exceptions_pkg.raise_loan_exceeds_limit(
            :NEW.loan_id,
            :NEW.amount_requested,
            v_max_loan
        );
    END IF;
END trg_enforce_loan_limit;
/

-- BR4: Dynamic interest rate (Base + Risk Premium, cap 15%)
CREATE OR REPLACE TRIGGER trg_set_interest_rate
BEFORE INSERT ON loans
FOR EACH ROW
BEGIN
    :NEW.interest_rate :=
        agrifin_validation_fns.fn_calc_interest_rate(:NEW.farmer_id);
END trg_set_interest_rate;
/

-- BR5: Immutable audit trail for all financial changes
CREATE OR REPLACE TRIGGER trg_audit_financial_changes
AFTER INSERT OR UPDATE OR DELETE ON loans
FOR EACH ROW
DECLARE
    v_action transaction_audit.action%TYPE;
    v_old_vals CLOB;
    v_new_vals CLOB;
BEGIN
    -- Determine action type
    IF INSERTING THEN v_action := 'INSERT';
    ELSIF UPDATING THEN v_action := 'UPDATE';
    ELSE v_action := 'DELETE';
    END IF;
    
    -- Capture old/new values as JSON-like strings
    IF DELETING OR UPDATING THEN
        v_old_vals := '{"loan_id":'||:OLD.loan_id||',"amount":'||:OLD.amount_requested||
                      ',"status":"'||:OLD.status||'"}';
    END IF;
    
    IF INSERTING OR UPDATING THEN
        v_new_vals := '{"loan_id":'||:NEW.loan_id||',"amount":'||:NEW.amount_requested||
                      ',"status":"'||:NEW.status||'"}';
    END IF;
    
    -- Insert audit record (NO COMMIT HERE - caller decides)
    INSERT INTO transaction_audit (
        table_name, record_id, action, old_values, new_values, changed_by, changed_at
    ) VALUES (
        'LOANS', 
        COALESCE(:NEW.loan_id, :OLD.loan_id),
        v_action,
        v_old_vals,
        v_new_vals,
        SYS_CONTEXT('USERENV','SESSION_USER'),
        SYSTIMESTAMP
    );
END trg_audit_financial_changes;
/

CREATE OR REPLACE TRIGGER trg_audit_repayment_changes
AFTER INSERT OR UPDATE OR DELETE ON repayments
FOR EACH ROW
DECLARE
    v_action    transaction_audit.action%TYPE;
    v_record_id transaction_audit.record_id%TYPE;
    v_old_vals  CLOB;
    v_new_vals  CLOB;
BEGIN
    IF INSERTING THEN
        v_action := 'INSERT';
    ELSIF UPDATING THEN
        v_action := 'UPDATE';
    ELSE
        v_action := 'DELETE';
    END IF;

    IF UPDATING OR DELETING THEN
        SELECT JSON_OBJECT(
                   'repayment_id' VALUE :OLD.repayment_id,
                   'loan_id' VALUE :OLD.loan_id,
                   'amount' VALUE :OLD.amount,
                   'payment_date' VALUE TO_CHAR(:OLD.payment_date, 'YYYY-MM-DD"T"HH24:MI:SS'),
                   'payment_method' VALUE :OLD.payment_method,
                   'recorded_by' VALUE :OLD.recorded_by
                   RETURNING CLOB
               )
        INTO v_old_vals
        FROM dual;
    END IF;

    IF INSERTING OR UPDATING THEN
        SELECT JSON_OBJECT(
                   'repayment_id' VALUE :NEW.repayment_id,
                   'loan_id' VALUE :NEW.loan_id,
                   'amount' VALUE :NEW.amount,
                   'payment_date' VALUE TO_CHAR(:NEW.payment_date, 'YYYY-MM-DD"T"HH24:MI:SS'),
                   'payment_method' VALUE :NEW.payment_method,
                   'recorded_by' VALUE :NEW.recorded_by
                   RETURNING CLOB
               )
        INTO v_new_vals
        FROM dual;
    END IF;

    v_record_id := COALESCE(:NEW.repayment_id, :OLD.repayment_id);

    INSERT INTO transaction_audit (
        table_name, record_id, action, old_values, new_values, changed_by, changed_at
    ) VALUES (
        'REPAYMENTS',
        v_record_id,
        v_action,
        v_old_vals,
        v_new_vals,
        SYS_CONTEXT('USERENV', 'SESSION_USER'),
        SYSTIMESTAMP
    );
END trg_audit_repayment_changes;
/

CREATE OR REPLACE TRIGGER trg_audit_harvest_changes
AFTER INSERT OR UPDATE OR DELETE ON harvests
FOR EACH ROW
DECLARE
    v_action    transaction_audit.action%TYPE;
    v_record_id transaction_audit.record_id%TYPE;
    v_old_vals  CLOB;
    v_new_vals  CLOB;
BEGIN
    IF INSERTING THEN
        v_action := 'INSERT';
    ELSIF UPDATING THEN
        v_action := 'UPDATE';
    ELSE
        v_action := 'DELETE';
    END IF;

    IF UPDATING OR DELETING THEN
        SELECT JSON_OBJECT(
                   'harvest_id' VALUE :OLD.harvest_id,
                   'farmer_id' VALUE :OLD.farmer_id,
                   'market_id' VALUE :OLD.market_id,
                   'commodity_id' VALUE :OLD.commodity_id,
                   'quantity_kg' VALUE :OLD.quantity_kg,
                   'price_per_kg' VALUE :OLD.price_per_kg,
                   'harvest_date' VALUE TO_CHAR(:OLD.harvest_date, 'YYYY-MM-DD'),
                   'season_year' VALUE :OLD.season_year,
                   'status' VALUE :OLD.status
                   RETURNING CLOB
               )
        INTO v_old_vals
        FROM dual;
    END IF;

    IF INSERTING OR UPDATING THEN
        SELECT JSON_OBJECT(
                   'harvest_id' VALUE :NEW.harvest_id,
                   'farmer_id' VALUE :NEW.farmer_id,
                   'market_id' VALUE :NEW.market_id,
                   'commodity_id' VALUE :NEW.commodity_id,
                   'quantity_kg' VALUE :NEW.quantity_kg,
                   'price_per_kg' VALUE :NEW.price_per_kg,
                   'harvest_date' VALUE TO_CHAR(:NEW.harvest_date, 'YYYY-MM-DD'),
                   'season_year' VALUE :NEW.season_year,
                   'status' VALUE :NEW.status
                   RETURNING CLOB
               )
        INTO v_new_vals
        FROM dual;
    END IF;

    v_record_id := COALESCE(:NEW.harvest_id, :OLD.harvest_id);

    INSERT INTO transaction_audit (
        table_name, record_id, action, old_values, new_values, changed_by, changed_at
    ) VALUES (
        'HARVESTS',
        v_record_id,
        v_action,
        v_old_vals,
        v_new_vals,
        SYS_CONTEXT('USERENV', 'SESSION_USER'),
        SYSTIMESTAMP
    );
END trg_audit_harvest_changes;
/

CREATE OR REPLACE TRIGGER trg_audit_market_price_benchmarks
AFTER INSERT OR UPDATE OR DELETE ON market_price_benchmarks
FOR EACH ROW
DECLARE
    v_action    transaction_audit.action%TYPE;
    v_record_id transaction_audit.record_id%TYPE;
    v_old_vals  CLOB;
    v_new_vals  CLOB;
BEGIN
    IF INSERTING THEN
        v_action := 'INSERT';
    ELSIF UPDATING THEN
        v_action := 'UPDATE';
    ELSE
        v_action := 'DELETE';
    END IF;

    IF UPDATING OR DELETING THEN
        SELECT JSON_OBJECT(
                   'benchmark_id' VALUE :OLD.benchmark_id,
                   'market_id' VALUE :OLD.market_id,
                   'commodity_id' VALUE :OLD.commodity_id,
                   'benchmark_date' VALUE TO_CHAR(:OLD.benchmark_date, 'YYYY-MM-DD'),
                   'price_rwf' VALUE :OLD.price_rwf,
                   'recorded_by' VALUE :OLD.recorded_by
                   RETURNING CLOB
               )
        INTO v_old_vals
        FROM dual;
    END IF;

    IF INSERTING OR UPDATING THEN
        SELECT JSON_OBJECT(
                   'benchmark_id' VALUE :NEW.benchmark_id,
                   'market_id' VALUE :NEW.market_id,
                   'commodity_id' VALUE :NEW.commodity_id,
                   'benchmark_date' VALUE TO_CHAR(:NEW.benchmark_date, 'YYYY-MM-DD'),
                   'price_rwf' VALUE :NEW.price_rwf,
                   'recorded_by' VALUE :NEW.recorded_by
                   RETURNING CLOB
               )
        INTO v_new_vals
        FROM dual;
    END IF;

    v_record_id := COALESCE(:NEW.benchmark_id, :OLD.benchmark_id);

    INSERT INTO transaction_audit (
        table_name, record_id, action, old_values, new_values, changed_by, changed_at
    ) VALUES (
        'MARKET_PRICE_BENCHMARKS',
        v_record_id,
        v_action,
        v_old_vals,
        v_new_vals,
        SYS_CONTEXT('USERENV', 'SESSION_USER'),
        SYSTIMESTAMP
    );
END trg_audit_market_price_benchmarks;
/

CREATE OR REPLACE TRIGGER trg_audit_price_deviation_alerts
AFTER INSERT OR UPDATE OR DELETE ON price_deviation_alerts
FOR EACH ROW
DECLARE
    v_action    transaction_audit.action%TYPE;
    v_record_id transaction_audit.record_id%TYPE;
    v_old_vals  CLOB;
    v_new_vals  CLOB;
BEGIN
    IF INSERTING THEN
        v_action := 'INSERT';
    ELSIF UPDATING THEN
        v_action := 'UPDATE';
    ELSE
        v_action := 'DELETE';
    END IF;

    IF UPDATING OR DELETING THEN
        SELECT JSON_OBJECT(
                   'alert_id' VALUE :OLD.alert_id,
                   'harvest_id' VALUE :OLD.harvest_id,
                   'submitted_price' VALUE :OLD.submitted_price,
                   'benchmark_price' VALUE :OLD.benchmark_price,
                   'deviation_pct' VALUE :OLD.deviation_pct,
                   'resolution' VALUE :OLD.resolution,
                   'reviewed_by' VALUE :OLD.reviewed_by,
                   'reviewed_at' VALUE TO_CHAR(
                       :OLD.reviewed_at, 'YYYY-MM-DD"T"HH24:MI:SS'
                   )
                   RETURNING CLOB
               )
        INTO v_old_vals
        FROM dual;
    END IF;

    IF INSERTING OR UPDATING THEN
        SELECT JSON_OBJECT(
                   'alert_id' VALUE :NEW.alert_id,
                   'harvest_id' VALUE :NEW.harvest_id,
                   'submitted_price' VALUE :NEW.submitted_price,
                   'benchmark_price' VALUE :NEW.benchmark_price,
                   'deviation_pct' VALUE :NEW.deviation_pct,
                   'resolution' VALUE :NEW.resolution,
                   'reviewed_by' VALUE :NEW.reviewed_by,
                   'reviewed_at' VALUE TO_CHAR(
                       :NEW.reviewed_at, 'YYYY-MM-DD"T"HH24:MI:SS'
                   )
                   RETURNING CLOB
               )
        INTO v_new_vals
        FROM dual;
    END IF;

    v_record_id := COALESCE(:NEW.alert_id, :OLD.alert_id);

    INSERT INTO transaction_audit (
        table_name, record_id, action, old_values, new_values, changed_by, changed_at
    ) VALUES (
        'PRICE_DEVIATION_ALERTS',
        v_record_id,
        v_action,
        v_old_vals,
        v_new_vals,
        SYS_CONTEXT('USERENV', 'SESSION_USER'),
        SYSTIMESTAMP
    );
END trg_audit_price_deviation_alerts;
/

-- BR6: Award repayment points once, only after the closed loan is fully repaid.
CREATE OR REPLACE TRIGGER trg_update_credit_score
FOR INSERT ON repayments
COMPOUND TRIGGER
    TYPE t_loan_ids IS TABLE OF loans.loan_id%TYPE INDEX BY PLS_INTEGER;
    g_loan_ids t_loan_ids;
    g_count    PLS_INTEGER := 0;

    AFTER EACH ROW IS
    BEGIN
        g_count := g_count + 1;
        g_loan_ids(g_count) := :NEW.loan_id;
    END AFTER EACH ROW;

    AFTER STATEMENT IS
        v_farmer_id       farmers.farmer_id%TYPE;
        v_current_score   farmers.credit_score%TYPE;
        v_previous_score  farmers.credit_score%TYPE;
        v_new_score       farmers.credit_score%TYPE;
        v_loan_status     loans.status%TYPE;
        v_amount_approved loans.amount_approved%TYPE;
        v_total_repaid    NUMBER;
        v_existing_scores PLS_INTEGER;
        v_event_id        repayments.repayment_id%TYPE;
    BEGIN
        FOR i IN 1..g_count LOOP
            SELECT l.farmer_id,
                   f.credit_score,
                   l.status,
                   l.amount_approved
            INTO v_farmer_id,
                 v_current_score,
                 v_loan_status,
                 v_amount_approved
            FROM loans l
            JOIN farmers f ON f.farmer_id = l.farmer_id
            WHERE l.loan_id = g_loan_ids(i)
            FOR UPDATE OF l.status;

            IF v_loan_status = 'CLOSED' AND v_amount_approved IS NOT NULL THEN
                SELECT NVL(SUM(r.amount), 0), MAX(r.repayment_id)
                INTO v_total_repaid, v_event_id
                FROM repayments r
                WHERE r.loan_id = g_loan_ids(i);

                IF v_total_repaid >= v_amount_approved THEN
                    SELECT COUNT(*)
                    INTO v_existing_scores
                    FROM credit_scores cs
                    JOIN repayments r ON r.repayment_id = cs.event_id
                    WHERE cs.event_type = 'REPAYMENT'
                      AND r.loan_id = g_loan_ids(i);

                    IF v_existing_scores = 0 THEN
                        v_previous_score := NVL(v_current_score, 50);
                        v_new_score := LEAST(
                            v_previous_score + agrifin_constants_pkg.c_credit_score_increase,
                            100
                        );

                        UPDATE farmers
                        SET credit_score = v_new_score
                        WHERE farmer_id = v_farmer_id;

                        INSERT INTO credit_scores (
                            farmer_id, previous_score, new_score, change_reason,
                            event_type, event_id, scored_at
                        ) VALUES (
                            v_farmer_id,
                            v_previous_score,
                            v_new_score,
                            'Full repayment +' ||
                                agrifin_constants_pkg.c_credit_score_increase || 'pts',
                            'REPAYMENT',
                            v_event_id,
                            SYSTIMESTAMP
                        );
                    END IF;
                END IF;
            END IF;
        END LOOP;
    END AFTER STATEMENT;
END trg_update_credit_score;
/

CREATE OR REPLACE TRIGGER trg_update_credit_score_on_default
AFTER UPDATE OF status ON loans
FOR EACH ROW
DECLARE
    v_previous_score farmers.credit_score%TYPE;
    v_new_score      farmers.credit_score%TYPE;
    v_existing_score PLS_INTEGER;
BEGIN
    IF :NEW.status = 'DEFAULTED'
       AND NVL(:OLD.status, 'APPLICATION') <> 'DEFAULTED' THEN
        SELECT NVL(credit_score, 50)
        INTO v_previous_score
        FROM farmers
        WHERE farmer_id = :NEW.farmer_id
        FOR UPDATE;

        SELECT COUNT(*)
        INTO v_existing_score
        FROM credit_scores
        WHERE event_type = 'DEFAULT'
          AND event_id = :NEW.loan_id;

        IF v_existing_score = 0 THEN
            v_new_score := GREATEST(
                v_previous_score - agrifin_constants_pkg.c_credit_score_decrease,
                0
            );

            UPDATE farmers
            SET credit_score = v_new_score
            WHERE farmer_id = :NEW.farmer_id;

            INSERT INTO credit_scores (
                farmer_id, previous_score, new_score, change_reason,
                event_type, event_id, scored_at
            ) VALUES (
                :NEW.farmer_id,
                v_previous_score,
                v_new_score,
                'Loan default -' ||
                    agrifin_constants_pkg.c_credit_score_decrease || 'pts',
                'DEFAULT',
                :NEW.loan_id,
                SYSTIMESTAMP
            );
        END IF;
    END IF;
END trg_update_credit_score_on_default;
/