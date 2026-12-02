-- Trigger status and source checks
SELECT trigger_name, table_name, status
FROM user_triggers
WHERE trigger_name IN (
    'TRG_AUDIT_FINANCIAL_CHANGES',
    'TRG_AUDIT_HARVEST_CHANGES',
    'TRG_AUDIT_MARKET_PRICE_BENCHMARKS',
    'TRG_AUDIT_PRICE_DEVIATION_ALERTS',
    'TRG_AUDIT_REPAYMENT_CHANGES',
    'TRG_AUTH_HARVESTS',
    'TRG_AUTH_LOANS',
    'TRG_AUTH_MARKET_PRICE_BENCHMARKS',
    'TRG_AUTH_PRICE_DEVIATION_ALERTS',
    'TRG_AUTH_REPAYMENTS',
    'TRG_AUTH_SYSTEM_CONFIG',
    'TRG_AUTH_USER_ACCOUNTS',
    'TRG_CHECK_FARMER_ACTIVE',
    'TRG_CHECK_FARMER_ACTIVE_LOANS',
    'TRG_ENFORCE_LOAN_LIMIT',
    'TRG_SET_INTEREST_RATE',
    'TRG_UPDATE_CREDIT_SCORE',
    'TRG_UPDATE_CREDIT_SCORE_ON_DEFAULT',
    'TRG_VALIDATE_HARVEST_PRICE',
    'TRG_LOG_PRICE_DEVIATION'
)
ORDER BY trigger_name;

SELECT name AS trigger_name, line, text
FROM user_source
WHERE type = 'TRIGGER'
  AND name IN (
      'TRG_AUDIT_FINANCIAL_CHANGES',
      'TRG_AUDIT_HARVEST_CHANGES',
      'TRG_AUDIT_MARKET_PRICE_BENCHMARKS',
      'TRG_AUDIT_PRICE_DEVIATION_ALERTS',
      'TRG_AUDIT_REPAYMENT_CHANGES',
      'TRG_AUTH_HARVESTS',
      'TRG_AUTH_LOANS',
      'TRG_AUTH_MARKET_PRICE_BENCHMARKS',
      'TRG_AUTH_PRICE_DEVIATION_ALERTS',
      'TRG_AUTH_REPAYMENTS',
      'TRG_AUTH_SYSTEM_CONFIG',
      'TRG_AUTH_USER_ACCOUNTS',
      'TRG_CHECK_FARMER_ACTIVE',
      'TRG_CHECK_FARMER_ACTIVE_LOANS',
      'TRG_ENFORCE_LOAN_LIMIT',
      'TRG_SET_INTEREST_RATE',
      'TRG_UPDATE_CREDIT_SCORE',
      'TRG_UPDATE_CREDIT_SCORE_ON_DEFAULT',
      'TRG_VALIDATE_HARVEST_PRICE',
      'TRG_LOG_PRICE_DEVIATION'
  )
  AND TRIM(text) NOT LIKE '--%'
  AND (UPPER(text) LIKE '%COMMIT%' OR UPPER(text) LIKE '%ROLLBACK%')
ORDER BY name, line;
-- The source check should return no rows.

-- Behavioral tests use temporary rows and roll them back, including trigger
-- side effects. Run as the schema owner with SERVEROUTPUT enabled.
SET SERVEROUTPUT ON;
DECLARE
    c_test_score    CONSTANT farmers.credit_score%TYPE := 75;
    c_test_quantity CONSTANT harvests.quantity_kg%TYPE := 1000;
    c_test_price    CONSTANT harvests.price_per_kg%TYPE := 100;
    c_loan_amount   CONSTANT loans.amount_requested%TYPE := 1000;

    v_market_id       markets.market_id%TYPE;
    v_commodity_id    commodities.commodity_id%TYPE;
    v_benchmark_avg   clean_wfp_prices.price_rwf%TYPE;
    v_test_price      harvests.price_per_kg%TYPE;
    v_harvest_status  harvests.status%TYPE;
    v_active_farmer   farmers.farmer_id%TYPE;
    v_inactive_farmer farmers.farmer_id%TYPE;
    v_inactive_harvest_id harvests.harvest_id%TYPE;
    v_harvest_id      harvests.harvest_id%TYPE;
    v_deviation_harvest_id harvests.harvest_id%TYPE;
    v_loan_id         loans.loan_id%TYPE;
    v_repayment_id    repayments.repayment_id%TYPE;
    v_max_loan        NUMBER;
    v_expected_max_loan NUMBER;
    v_actual_rate     loans.interest_rate%TYPE;
    v_expected_rate   NUMBER;
    v_base_rate       NUMBER;
    v_completed_loans PLS_INTEGER;
    v_defaulted_loans PLS_INTEGER;
    v_row_count       PLS_INTEGER;
    v_score           farmers.credit_score%TYPE;

    PROCEDURE assert_true(p_condition BOOLEAN, p_message VARCHAR2) IS
    BEGIN
        IF p_condition IS NULL OR NOT p_condition THEN
            RAISE_APPLICATION_ERROR(-20990, p_message);
        END IF;
    END assert_true;

    PROCEDURE insert_harvest(
        p_farmer_id IN farmers.farmer_id%TYPE,
        p_price     IN harvests.price_per_kg%TYPE,
        p_harvest_id OUT harvests.harvest_id%TYPE,
        p_season_year IN harvests.season_year%TYPE DEFAULT EXTRACT(YEAR FROM SYSDATE)
    ) IS
    BEGIN
        INSERT INTO harvests (
            farmer_id, market_id, commodity_id, quantity_kg,
            price_per_kg, harvest_date, season_year
        ) VALUES (
            p_farmer_id, v_market_id, v_commodity_id, c_test_quantity,
            p_price, TRUNC(SYSDATE), p_season_year
        )
        RETURNING harvest_id INTO p_harvest_id;
    END insert_harvest;
BEGIN
    SAVEPOINT trigger_test_start;

    MERGE INTO user_accounts target
    USING (
        SELECT SYS_CONTEXT('USERENV', 'SESSION_USER') AS username,
               role_id
        FROM user_roles
        WHERE role_name = 'SYSTEM_ADMIN'
    ) source
    ON (target.username = source.username)
    WHEN MATCHED THEN
        UPDATE SET target.role_id = source.role_id,
                   target.linked_farmer_id = NULL,
                   target.is_active = 'Y'
    WHEN NOT MATCHED THEN
        INSERT (username, role_id, linked_farmer_id, is_active)
        VALUES (source.username, source.role_id, NULL, 'Y');

    SELECT market_id
    INTO v_market_id
    FROM markets
    WHERE ROWNUM = 1;

    SELECT commodity_id
    INTO v_commodity_id
    FROM commodities
    WHERE ROWNUM = 1;

    MERGE INTO market_price_benchmarks target
    USING (
        SELECT v_market_id AS market_id,
               v_commodity_id AS commodity_id,
               TRUNC(SYSDATE) AS benchmark_date
        FROM dual
    ) source
    ON (
        target.market_id = source.market_id
        AND target.commodity_id = source.commodity_id
        AND target.benchmark_date = source.benchmark_date
    )
    WHEN MATCHED THEN
        UPDATE SET target.price_rwf = c_test_price
    WHEN NOT MATCHED THEN
        INSERT (market_id, commodity_id, benchmark_date, price_rwf, recorded_by)
        VALUES (source.market_id, source.commodity_id, source.benchmark_date,
                c_test_price, SYS_CONTEXT('USERENV', 'SESSION_USER'));

    v_benchmark_avg := agrifin_validation_fns.fn_get_benchmark_price(
        v_market_id,
        v_commodity_id
    );
    v_test_price := c_test_price;
    assert_true(
        v_benchmark_avg = c_test_price,
        'BR2 did not prioritize the current daily benchmark.'
    );

    SELECT COUNT(*)
    INTO v_row_count
    FROM user_triggers
    WHERE status = 'ENABLED'
      AND trigger_name IN (
          'TRG_AUDIT_FINANCIAL_CHANGES',
          'TRG_AUDIT_HARVEST_CHANGES',
          'TRG_AUDIT_MARKET_PRICE_BENCHMARKS',
          'TRG_AUDIT_PRICE_DEVIATION_ALERTS',
          'TRG_AUDIT_REPAYMENT_CHANGES',
          'TRG_AUTH_HARVESTS',
          'TRG_AUTH_LOANS',
          'TRG_AUTH_MARKET_PRICE_BENCHMARKS',
          'TRG_AUTH_PRICE_DEVIATION_ALERTS',
          'TRG_AUTH_REPAYMENTS',
          'TRG_AUTH_SYSTEM_CONFIG',
          'TRG_AUTH_USER_ACCOUNTS',
          'TRG_CHECK_FARMER_ACTIVE',
          'TRG_CHECK_FARMER_ACTIVE_LOANS',
          'TRG_ENFORCE_LOAN_LIMIT',
          'TRG_SET_INTEREST_RATE',
          'TRG_UPDATE_CREDIT_SCORE',
          'TRG_UPDATE_CREDIT_SCORE_ON_DEFAULT',
          'TRG_VALIDATE_HARVEST_PRICE',
          'TRG_LOG_PRICE_DEVIATION'
      );
    assert_true(v_row_count = 20, 'Expected all twenty AgriFin triggers to be enabled.');

    INSERT INTO farmers (
        national_id, full_name, phone, district, status, credit_score
    ) VALUES (
        'T' || SUBSTR(RAWTOHEX(SYS_GUID()), 1, 19),
        'Trigger Test Active', '0780000000', 'Test', 'ACTIVE', c_test_score
    )
    RETURNING farmer_id INTO v_active_farmer;

    INSERT INTO farmers (
        national_id, full_name, phone, district, status, credit_score
    ) VALUES (
        'T' || SUBSTR(RAWTOHEX(SYS_GUID()), 1, 19),
        'Trigger Test Inactive', '0780000001', 'Test', 'INACTIVE', c_test_score
    )
    RETURNING farmer_id INTO v_inactive_farmer;

    BEGIN
        insert_harvest(v_inactive_farmer, v_test_price, v_harvest_id);
        RAISE_APPLICATION_ERROR(-20992, 'BR1 accepted a harvest for an inactive farmer.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20001 THEN
                DBMS_OUTPUT.PUT_LINE('BR1 PASS: inactive farmer harvest rejected.');
            ELSE
                RAISE;
            END IF;
    END;

    UPDATE farmers
    SET status = 'ACTIVE'
    WHERE farmer_id = v_inactive_farmer;
    insert_harvest(v_inactive_farmer, v_test_price, v_inactive_harvest_id);
    UPDATE farmers
    SET status = 'INACTIVE'
    WHERE farmer_id = v_inactive_farmer;

    insert_harvest(v_active_farmer, v_test_price, v_harvest_id);
    DBMS_OUTPUT.PUT_LINE('BR1 PASS: active farmer harvest accepted.');
    SELECT COUNT(*)
    INTO v_row_count
    FROM transaction_audit
    WHERE table_name = 'HARVESTS'
      AND record_id = v_harvest_id
      AND action = 'INSERT';
    assert_true(v_row_count = 1, 'BR5 did not audit the harvest insert.');
    DBMS_OUTPUT.PUT_LINE('BR5 PASS: harvest insert recorded in the audit table.');

    insert_harvest(v_active_farmer, v_test_price, v_harvest_id);
    insert_harvest(v_active_farmer, v_test_price, v_harvest_id);
    insert_harvest(
        v_active_farmer,
        v_test_price,
        v_harvest_id,
        EXTRACT(YEAR FROM SYSDATE) - 1
    );

    BEGIN
        INSERT INTO loans (
            farmer_id, harvest_id, amount_requested, interest_rate, term_months
        ) VALUES (
            v_inactive_farmer, v_inactive_harvest_id, c_loan_amount, 0, 6
        );
        RAISE_APPLICATION_ERROR(-20994, 'BR1 accepted a loan for an inactive farmer.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20001 THEN
                DBMS_OUTPUT.PUT_LINE('BR1 PASS: inactive farmer loan rejected.');
            ELSE
                RAISE;
            END IF;
    END;

    v_max_loan := agrifin_validation_fns.fn_calc_max_loan(v_active_farmer);
    assert_true(v_max_loan > c_loan_amount, 'Fixture harvest does not support a test loan.');
    v_expected_max_loan :=
        c_test_quantity * v_test_price * 4 *
        agrifin_constants_pkg.c_max_loan_to_harvest_pct;
    assert_true(
        ABS(v_max_loan - v_expected_max_loan) < 0.01,
        'BR3 did not aggregate harvest value across the latest two seasons.'
    );
    DBMS_OUTPUT.PUT_LINE('BR3 PASS: harvest totals are aggregated by season.');

    SELECT TO_NUMBER(param_value)
    INTO v_base_rate
    FROM system_config
    WHERE param_name = 'BASE_INTEREST_RATE';

    BEGIN
        INSERT INTO loans (
            farmer_id, harvest_id, amount_requested, interest_rate, term_months
        ) VALUES (
            v_active_farmer, v_harvest_id, v_max_loan + 1, 0, 6
        );
        RAISE_APPLICATION_ERROR(-20995, 'BR3 accepted a loan above its calculated limit.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20003 THEN
                DBMS_OUTPUT.PUT_LINE('BR3 PASS: over-limit loan rejected.');
            ELSE
                RAISE;
            END IF;
    END;

    INSERT INTO loans (
        farmer_id, harvest_id, amount_requested, interest_rate, term_months
    ) VALUES (
        v_active_farmer, v_harvest_id, c_loan_amount, 0, 6
    )
    RETURNING loan_id INTO v_loan_id;

    insert_harvest(
        v_active_farmer,
        ROUND(v_benchmark_avg * 1.5, 2),
        v_deviation_harvest_id
    );

    SELECT status
    INTO v_harvest_status
    FROM harvests
    WHERE harvest_id = v_deviation_harvest_id;
    assert_true(
        v_harvest_status = 'PENDING',
        'BR2 did not hold the out-of-range harvest for officer review.'
    );

    SELECT COUNT(*)
    INTO v_row_count
    FROM price_deviation_alerts
    WHERE harvest_id = v_deviation_harvest_id
      AND resolution = 'PENDING'
      AND benchmark_price = v_benchmark_avg
      AND ABS(deviation_pct - 50) < 0.01;
    assert_true(
        v_row_count = 1,
        'BR2 did not create one review alert with the correct deviation.'
    );
    DBMS_OUTPUT.PUT_LINE('BR2 PASS: outlier held pending and logged for officer review.');

    SELECT interest_rate
    INTO v_actual_rate
    FROM loans
    WHERE loan_id = v_loan_id;

    v_expected_rate := v_base_rate;
    assert_true(
        ABS(v_actual_rate - v_expected_rate) < 0.00005,
        'BR4 did not use the configured base rate for a farmer with no completed loans.'
    );
    DBMS_OUTPUT.PUT_LINE('BR4 PASS: no-history rate uses the configured base rate.');

    SELECT COUNT(*)
    INTO v_row_count
    FROM transaction_audit
    WHERE table_name = 'LOANS'
      AND record_id = v_loan_id
      AND action = 'INSERT';
    assert_true(v_row_count = 1, 'BR5 did not write exactly one loan audit record.');
    DBMS_OUTPUT.PUT_LINE('BR5 PASS: loan insert recorded in the audit table.');

    UPDATE loans
    SET status = 'APPROVED'
    WHERE loan_id = v_loan_id;

    SELECT COUNT(*)
    INTO v_row_count
    FROM transaction_audit
    WHERE table_name = 'LOANS'
      AND record_id = v_loan_id
      AND action = 'UPDATE';
    assert_true(v_row_count = 1, 'BR5 did not record the loan update.');

    DELETE FROM loans
    WHERE loan_id = v_loan_id;

    SELECT COUNT(*)
    INTO v_row_count
    FROM transaction_audit
    WHERE table_name = 'LOANS'
      AND record_id = v_loan_id
      AND action = 'DELETE';
    assert_true(v_row_count = 1, 'BR5 did not record the loan deletion.');
    DBMS_OUTPUT.PUT_LINE('BR5 PASS: loan insert, update, and delete were audited.');

    INSERT INTO loans (
        farmer_id, harvest_id, amount_requested, amount_approved,
        interest_rate, term_months, status
    ) VALUES (
        v_active_farmer, v_harvest_id, c_loan_amount, c_loan_amount,
        0, 6, 'CLOSED'
    )
    RETURNING loan_id INTO v_loan_id;

    INSERT INTO repayments (
        loan_id, amount, payment_date, payment_method, recorded_by
    ) VALUES (
        v_loan_id, 400, TRUNC(SYSDATE), 'CASH', 'TRIGGER_TEST'
    )
    RETURNING repayment_id INTO v_repayment_id;

    SELECT COUNT(*)
    INTO v_row_count
    FROM transaction_audit
    WHERE table_name = 'REPAYMENTS'
      AND record_id = v_repayment_id
      AND action = 'INSERT';
    assert_true(v_row_count = 1, 'BR5 did not audit the repayment insert.');

    UPDATE repayments
    SET recorded_by = 'TRIGGER_TEST_EDITED'
    WHERE repayment_id = v_repayment_id;

    SELECT COUNT(*)
    INTO v_row_count
    FROM transaction_audit
    WHERE table_name = 'REPAYMENTS'
      AND record_id = v_repayment_id
      AND action = 'UPDATE';
    assert_true(v_row_count = 1, 'BR5 did not audit the repayment update.');

    SELECT COUNT(*)
    INTO v_row_count
    FROM credit_scores cs
    JOIN repayments r ON r.repayment_id = cs.event_id
    WHERE cs.event_type = 'REPAYMENT'
      AND r.loan_id = v_loan_id;
    assert_true(v_row_count = 0, 'BR6 awarded points before the balance reached zero.');

    INSERT INTO repayments (
        loan_id, amount, payment_date, payment_method, recorded_by
    ) VALUES (
        v_loan_id, 600, TRUNC(SYSDATE), 'CASH', 'TRIGGER_TEST'
    );

    SELECT COUNT(*)
    INTO v_row_count
    FROM credit_scores cs
    JOIN repayments r ON r.repayment_id = cs.event_id
    WHERE cs.event_type = 'REPAYMENT'
      AND r.loan_id = v_loan_id;
    assert_true(v_row_count = 1, 'BR6 did not award points on full repayment.');

    INSERT INTO repayments (
        loan_id, amount, payment_date, payment_method, recorded_by
    ) VALUES (
        v_loan_id, 10, TRUNC(SYSDATE), 'CASH', 'TRIGGER_TEST'
    )
    RETURNING repayment_id INTO v_repayment_id;

    SELECT COUNT(*)
    INTO v_row_count
    FROM credit_scores cs
    JOIN repayments r ON r.repayment_id = cs.event_id
    WHERE cs.event_type = 'REPAYMENT'
      AND r.loan_id = v_loan_id;
    assert_true(v_row_count = 1, 'BR6 awarded repayment points more than once for a loan.');

    DELETE FROM repayments
    WHERE repayment_id = v_repayment_id;

    SELECT COUNT(*)
    INTO v_row_count
    FROM transaction_audit
    WHERE table_name = 'REPAYMENTS'
      AND record_id = v_repayment_id
      AND action = 'DELETE';
    assert_true(v_row_count = 1, 'BR5 did not audit the repayment deletion.');

    SELECT credit_score
    INTO v_score
    FROM farmers
    WHERE farmer_id = v_active_farmer;
    assert_true(v_score = c_test_score + 10, 'BR6 updated the farmer score incorrectly.');
    DBMS_OUTPUT.PUT_LINE('BR6 PASS: points awarded once after the loan was fully repaid.');

    INSERT INTO loans (
        farmer_id, harvest_id, amount_requested, amount_approved,
        interest_rate, term_months
    ) VALUES (
        v_active_farmer, v_harvest_id, c_loan_amount, c_loan_amount,
        0, 6
    )
    RETURNING loan_id INTO v_loan_id;

    UPDATE loans
    SET status = 'DEFAULTED'
    WHERE loan_id = v_loan_id;

    SELECT credit_score
    INTO v_score
    FROM farmers
    WHERE farmer_id = v_active_farmer;
    assert_true(
        v_score = c_test_score + agrifin_constants_pkg.c_credit_score_increase
                 - agrifin_constants_pkg.c_credit_score_decrease,
        'BR6 did not subtract the default penalty.'
    );

    SELECT COUNT(*)
    INTO v_row_count
    FROM credit_scores
    WHERE event_type = 'DEFAULT'
      AND event_id = v_loan_id;
    assert_true(v_row_count = 1, 'BR6 did not log the default score event.');

    UPDATE loans
    SET status = 'DEFAULTED'
    WHERE loan_id = v_loan_id;

    SELECT COUNT(*)
    INTO v_row_count
    FROM credit_scores
    WHERE event_type = 'DEFAULT'
      AND event_id = v_loan_id;
    assert_true(v_row_count = 1, 'BR6 applied a default penalty more than once.');
    DBMS_OUTPUT.PUT_LINE('BR6 PASS: default penalty applied and logged once.');

    SELECT COUNT(*),
           COUNT(CASE WHEN status = 'DEFAULTED' THEN 1 END)
    INTO v_completed_loans, v_defaulted_loans
    FROM loans
    WHERE farmer_id = v_active_farmer
      AND status IN ('CLOSED', 'DEFAULTED');

    v_expected_rate := LEAST(
        v_base_rate +
            (agrifin_constants_pkg.c_max_interest_rate - v_base_rate) *
            v_defaulted_loans / v_completed_loans,
        agrifin_constants_pkg.c_max_interest_rate
    );

    INSERT INTO loans (
        farmer_id, harvest_id, amount_requested, interest_rate, term_months
    ) VALUES (
        v_active_farmer, v_harvest_id, c_loan_amount, 0, 6
    )
    RETURNING loan_id INTO v_loan_id;

    SELECT interest_rate
    INTO v_actual_rate
    FROM loans
    WHERE loan_id = v_loan_id;
    assert_true(
        ABS(v_actual_rate - v_expected_rate) < 0.00005,
        'BR4 did not price the loan from completed and defaulted loan history.'
    );
    DBMS_OUTPUT.PUT_LINE('BR4 PASS: prior default history increased the rate.');

    ROLLBACK TO trigger_test_start;
    DBMS_OUTPUT.PUT_LINE('All trigger behavior tests passed; fixture data was rolled back.');
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO trigger_test_start;
        RAISE;
END;
/
