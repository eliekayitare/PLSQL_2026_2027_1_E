-- Additive, rerunnable credit-policy and repayment-schedule migration.
-- Run as the AgriFin schema owner after 02-workflow-columns-migration.sql.
DECLARE
    l_count PLS_INTEGER;

    PROCEDURE add_column(
        p_table_name  IN VARCHAR2,
        p_column_name IN VARCHAR2,
        p_definition  IN VARCHAR2
    ) IS
        l_column_count PLS_INTEGER;
    BEGIN
        SELECT COUNT(*)
        INTO l_column_count
        FROM user_tab_columns
        WHERE table_name = UPPER(p_table_name)
          AND column_name = UPPER(p_column_name);

        IF l_column_count = 0 THEN
            EXECUTE IMMEDIATE
                'ALTER TABLE ' || p_table_name || ' ADD (' || p_definition || ')';
        END IF;
    END add_column;
BEGIN
    add_column(
        'LOANS',
        'REPAYMENT_TERM_MONTHS',
        'repayment_term_months NUMBER DEFAULT 12 NOT NULL'
    );

    SELECT COUNT(*)
    INTO l_count
    FROM user_constraints
    WHERE constraint_name = 'CHK_LOAN_REPAYMENT_TERM';
    IF l_count = 0 THEN
        EXECUTE IMMEDIATE
            'ALTER TABLE loans ADD CONSTRAINT chk_loan_repayment_term ' ||
            'CHECK (repayment_term_months BETWEEN 1 AND 36)';
    END IF;

    SELECT COUNT(*)
    INTO l_count
    FROM user_tables
    WHERE table_name = 'CREDIT_RISK_POLICY';
    IF l_count = 0 THEN
        EXECUTE IMMEDIATE q'[
            CREATE TABLE credit_risk_policy (
                policy_id NUMBER PRIMARY KEY,
                base_interest_rate_pct NUMBER(5,2) NOT NULL,
                late_payment_premium_pct NUMBER(5,2) NOT NULL,
                default_premium_pct NUMBER(5,2) NOT NULL,
                maximum_interest_rate_pct NUMBER(5,2) NOT NULL,
                grace_period_days NUMBER NOT NULL,
                updated_by VARCHAR2(100) NOT NULL,
                updated_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
                CONSTRAINT chk_credit_policy_singleton CHECK (policy_id = 1),
                CONSTRAINT chk_credit_policy_rates CHECK (
                    base_interest_rate_pct BETWEEN 0 AND 15
                    AND late_payment_premium_pct BETWEEN 0 AND 15
                    AND default_premium_pct BETWEEN 0 AND 15
                    AND maximum_interest_rate_pct BETWEEN 0 AND 15
                    AND base_interest_rate_pct <= maximum_interest_rate_pct
                    AND grace_period_days BETWEEN 0 AND 180
                )
            )
        ]';
    END IF;

    SELECT COUNT(*)
    INTO l_count
    FROM user_tables
    WHERE table_name = 'LOAN_REPAYMENT_SCHEDULES';
    IF l_count = 0 THEN
        EXECUTE IMMEDIATE q'[
            CREATE TABLE loan_repayment_schedules (
                schedule_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
                loan_id NUMBER NOT NULL REFERENCES loans(loan_id),
                installment_number NUMBER NOT NULL,
                due_date DATE NOT NULL,
                expected_amount NUMBER(12,2) NOT NULL,
                created_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
                CONSTRAINT uq_loan_schedule_installment
                    UNIQUE (loan_id, installment_number),
                CONSTRAINT chk_schedule_installment_number
                    CHECK (installment_number BETWEEN 1 AND 36),
                CONSTRAINT chk_schedule_expected_amount
                    CHECK (expected_amount > 0)
            )
        ]';
    END IF;

    SELECT COUNT(*)
    INTO l_count
    FROM user_tables
    WHERE table_name = 'LOAN_REPAYMENT_ALLOCATIONS';
    IF l_count = 0 THEN
        EXECUTE IMMEDIATE q'[
            CREATE TABLE loan_repayment_allocations (
                allocation_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
                repayment_id NUMBER NOT NULL REFERENCES repayments(repayment_id),
                schedule_id NUMBER NOT NULL
                    REFERENCES loan_repayment_schedules(schedule_id),
                amount_allocated NUMBER(12,2) NOT NULL,
                allocated_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
                CONSTRAINT uq_repayment_schedule_allocation
                    UNIQUE (repayment_id, schedule_id),
                CONSTRAINT chk_repayment_allocation_amount
                    CHECK (amount_allocated > 0)
            )
        ]';
    END IF;

    SELECT COUNT(*)
    INTO l_count
    FROM user_tables
    WHERE table_name = 'FARMER_CREDIT_SCORE_HISTORY';
    IF l_count = 0 THEN
        EXECUTE IMMEDIATE q'[
            CREATE TABLE farmer_credit_score_history (
                score_history_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
                farmer_id NUMBER NOT NULL REFERENCES farmers(farmer_id),
                credit_score NUMBER NOT NULL,
                reason VARCHAR2(500) NOT NULL,
                loan_id NUMBER REFERENCES loans(loan_id),
                repayment_id NUMBER REFERENCES repayments(repayment_id),
                recorded_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
                CONSTRAINT chk_credit_score_range
                    CHECK (credit_score BETWEEN 300 AND 850)
            )
        ]';
    END IF;
END;
/

DECLARE
    l_count PLS_INTEGER;
BEGIN
    FOR loan_record IN (
        SELECT loan_id,
               amount,
               interest_rate,
               repayment_term_months,
               TRUNC(COALESCE(disbursed_at, approved_at, applied_at)) AS start_date
        FROM loans
        WHERE status IN ('DISBURSED', 'CLOSED')
    ) LOOP
        SELECT COUNT(*)
        INTO l_count
        FROM loan_repayment_schedules
        WHERE loan_id = loan_record.loan_id;

        IF l_count = 0 THEN
            FOR installment_number IN 1 .. loan_record.repayment_term_months LOOP
                INSERT INTO loan_repayment_schedules (
                    loan_id,
                    installment_number,
                    due_date,
                    expected_amount
                )
                VALUES (
                    loan_record.loan_id,
                    installment_number,
                    ADD_MONTHS(loan_record.start_date, installment_number),
                    CASE
                        WHEN installment_number = loan_record.repayment_term_months
                        THEN ROUND(
                            loan_record.amount
                                * (1 + loan_record.interest_rate / 100),
                            2
                        ) - (
                            ROUND(
                                loan_record.amount
                                    * (1 + loan_record.interest_rate / 100)
                                    / loan_record.repayment_term_months,
                                2
                            ) * (loan_record.repayment_term_months - 1)
                        )
                        ELSE ROUND(
                            loan_record.amount
                                * (1 + loan_record.interest_rate / 100)
                                / loan_record.repayment_term_months,
                            2
                        )
                    END
                );
            END LOOP;
        END IF;

        FOR repayment_record IN (
            SELECT repayment_id, amount_paid
            FROM repayments
            WHERE loan_id = loan_record.loan_id
            ORDER BY payment_date, repayment_id
        ) LOOP
            SELECT COUNT(*)
            INTO l_count
            FROM loan_repayment_allocations
            WHERE repayment_id = repayment_record.repayment_id;

            IF l_count = 0 THEN
                DECLARE
                    l_remaining_amount NUMBER(12,2) :=
                        repayment_record.amount_paid;
                    l_already_paid NUMBER(12,2);
                    l_available_amount NUMBER(12,2);
                    l_allocated_amount NUMBER(12,2);
                BEGIN
                    FOR installment_record IN (
                        SELECT schedule_id, expected_amount
                        FROM loan_repayment_schedules
                        WHERE loan_id = loan_record.loan_id
                        ORDER BY installment_number
                    ) LOOP
                        EXIT WHEN l_remaining_amount <= 0;

                        SELECT NVL(SUM(amount_allocated), 0)
                        INTO l_already_paid
                        FROM loan_repayment_allocations
                        WHERE schedule_id = installment_record.schedule_id;

                        l_available_amount :=
                            installment_record.expected_amount - l_already_paid;
                        IF l_available_amount > 0 THEN
                            l_allocated_amount := LEAST(
                                l_remaining_amount,
                                l_available_amount
                            );
                            INSERT INTO loan_repayment_allocations (
                                repayment_id, schedule_id, amount_allocated
                            )
                            VALUES (
                                repayment_record.repayment_id,
                                installment_record.schedule_id,
                                l_allocated_amount
                            );
                            l_remaining_amount :=
                                l_remaining_amount - l_allocated_amount;
                        END IF;
                    END LOOP;
                END;
            END IF;
        END LOOP;
    END LOOP;

    MERGE INTO credit_risk_policy target
    USING (SELECT 1 AS policy_id FROM dual) source
    ON (target.policy_id = source.policy_id)
    WHEN NOT MATCHED THEN
        INSERT (
            policy_id,
            base_interest_rate_pct,
            late_payment_premium_pct,
            default_premium_pct,
            maximum_interest_rate_pct,
            grace_period_days,
            updated_by
        )
        VALUES (1, 8, 0.5, 2, 15, 30, USER);
END;
/

CREATE OR REPLACE VIEW v_loan_repayment_status AS
WITH installment_payments AS (
    SELECT
        s.schedule_id,
        s.loan_id,
        s.installment_number,
        s.due_date,
        s.expected_amount,
        NVL(SUM(a.amount_allocated), 0) AS amount_paid,
        NVL(SUM(CASE
            WHEN r.payment_date <= s.due_date
            THEN a.amount_allocated
            ELSE 0
        END), 0) AS amount_paid_by_due_date
    FROM loan_repayment_schedules s
    LEFT JOIN loan_repayment_allocations a
      ON a.schedule_id = s.schedule_id
    LEFT JOIN repayments r ON r.repayment_id = a.repayment_id
    GROUP BY
        s.schedule_id,
        s.loan_id,
        s.installment_number,
        s.due_date,
        s.expected_amount
)
SELECT
    ip.schedule_id,
    ip.loan_id,
    ip.installment_number,
    ip.due_date,
    ip.expected_amount,
    ip.amount_paid,
    GREATEST(ip.expected_amount - ip.amount_paid, 0) AS outstanding_amount,
    CASE
        WHEN ip.amount_paid >= ip.expected_amount
         AND ip.amount_paid_by_due_date >= ip.expected_amount THEN 'PAID'
        WHEN ip.amount_paid >= ip.expected_amount THEN 'PAID_LATE'
        WHEN ip.due_date < TRUNC(SYSDATE) - policy.grace_period_days
            THEN 'DEFAULTED'
        WHEN ip.due_date < TRUNC(SYSDATE) THEN 'OVERDUE'
        WHEN ip.amount_paid > 0 THEN 'PARTIAL'
        ELSE 'PENDING'
    END AS installment_status
FROM installment_payments ip
CROSS JOIN credit_risk_policy policy
WHERE policy.policy_id = 1;
/

CREATE OR REPLACE VIEW v_district_loan_portfolio AS
WITH loan_balances AS (
    SELECT
        l.loan_id,
        l.farmer_id,
        l.status,
        l.amount,
        SUM(s.expected_amount) AS scheduled_total_rwf,
        SUM(GREATEST(s.expected_amount - NVL(paid.amount_paid, 0), 0))
            AS outstanding_amount_rwf,
        MAX(CASE WHEN schedule_status.installment_status = 'DEFAULTED'
            THEN 1 ELSE 0 END) AS has_defaulted_installment
    FROM loans l
    LEFT JOIN loan_repayment_schedules s ON s.loan_id = l.loan_id
    LEFT JOIN (
        SELECT schedule_id, SUM(amount_allocated) AS amount_paid
        FROM loan_repayment_allocations
        GROUP BY schedule_id
    ) paid ON paid.schedule_id = s.schedule_id
    LEFT JOIN v_loan_repayment_status schedule_status
      ON schedule_status.schedule_id = s.schedule_id
    GROUP BY l.loan_id, l.farmer_id, l.status, l.amount
)
SELECT
    d.district_id,
    d.district_name,
    COUNT(lb.loan_id) AS loan_count,
    SUM(CASE WHEN lb.status IN ('APPROVED', 'DISBURSED', 'CLOSED')
        THEN lb.amount ELSE 0 END) AS approved_principal_rwf,
    SUM(CASE WHEN lb.status = 'DISBURSED'
        THEN NVL(lb.outstanding_amount_rwf, 0) ELSE 0 END)
        AS outstanding_balance_rwf,
    SUM(CASE WHEN lb.status = 'DISBURSED'
              AND lb.has_defaulted_installment = 1
        THEN 1 ELSE 0 END) AS defaulted_loan_count,
    ROUND(
        100 * SUM(CASE WHEN lb.status = 'DISBURSED'
                        AND lb.has_defaulted_installment = 1
                  THEN 1 ELSE 0 END)
        / NULLIF(SUM(CASE WHEN lb.status = 'DISBURSED' THEN 1 ELSE 0 END), 0),
        2
    ) AS disbursed_loan_default_rate_pct
FROM districts d
LEFT JOIN farmers f ON f.district_id = d.district_id
LEFT JOIN loan_balances lb ON lb.farmer_id = f.farmer_id
GROUP BY d.district_id, d.district_name;
/
