SET SERVEROUTPUT ON;
DECLARE
    v_admin_role_id      user_roles.role_id%TYPE;
    v_farmer_role_id     user_roles.role_id%TYPE;
    v_officer_role_id    user_roles.role_id%TYPE;
    v_farmer_id          farmers.farmer_id%TYPE;
    v_other_farmer_id    farmers.farmer_id%TYPE;
    v_harvest_id         harvests.harvest_id%TYPE;
    v_deviation_harvest_id harvests.harvest_id%TYPE;
    v_other_harvest_id   harvests.harvest_id%TYPE;
    v_alert_id           price_deviation_alerts.alert_id%TYPE;
    v_rejected_loan_id   loans.loan_id%TYPE;
    v_market_id          markets.market_id%TYPE;
    v_commodity_id       commodities.commodity_id%TYPE;
    v_test_price         harvests.price_per_kg%TYPE;
    v_recorded_by        market_price_benchmarks.recorded_by%TYPE;
    v_loan_id            loans.loan_id%TYPE;
    v_repayment_id       repayments.repayment_id%TYPE;
    v_row_count          PLS_INTEGER;

    PROCEDURE set_session_role(
        p_role_name IN user_roles.role_name%TYPE,
        p_farmer_id IN user_accounts.linked_farmer_id%TYPE DEFAULT NULL
    ) IS
    BEGIN
        UPDATE user_accounts
        SET role_id = CASE p_role_name
                          WHEN 'FARMER' THEN v_farmer_role_id
                          WHEN 'MARKET_OFFICER' THEN v_officer_role_id
                          ELSE v_admin_role_id
                      END,
            linked_farmer_id = p_farmer_id,
            is_active = 'Y'
        WHERE username = SYS_CONTEXT('USERENV', 'SESSION_USER');
    END set_session_role;
BEGIN
    SAVEPOINT authorization_test_start;

    SELECT role_id INTO v_admin_role_id
    FROM user_roles
    WHERE role_name = 'SYSTEM_ADMIN';

    SELECT role_id INTO v_farmer_role_id
    FROM user_roles
    WHERE role_name = 'FARMER';

    SELECT role_id INTO v_officer_role_id
    FROM user_roles
    WHERE role_name = 'MARKET_OFFICER';

    MERGE INTO user_accounts target
    USING (
        SELECT SYS_CONTEXT('USERENV', 'SESSION_USER') AS username,
               v_admin_role_id AS role_id
        FROM dual
    ) source
    ON (target.username = source.username)
    WHEN MATCHED THEN
        UPDATE SET target.role_id = source.role_id,
                   target.linked_farmer_id = NULL,
                   target.is_active = 'Y'
    WHEN NOT MATCHED THEN
        INSERT (username, role_id, linked_farmer_id, is_active)
        VALUES (source.username, source.role_id, NULL, 'Y');

    INSERT INTO farmers (
        national_id, full_name, phone, district, status, credit_score
    ) VALUES (
        'A' || SUBSTR(RAWTOHEX(SYS_GUID()), 1, 19),
        'Authorization Test Farmer', '0780000100', 'Test', 'ACTIVE', 50
    )
    RETURNING farmer_id INTO v_farmer_id;

    INSERT INTO farmers (
        national_id, full_name, phone, district, status, credit_score
    ) VALUES (
        'A' || SUBSTR(RAWTOHEX(SYS_GUID()), 1, 19),
        'Authorization Test Other Farmer', '0780000101', 'Test', 'ACTIVE', 50
    )
    RETURNING farmer_id INTO v_other_farmer_id;

    BEGIN
        SELECT market_id, commodity_id, avg_price
        INTO v_market_id, v_commodity_id, v_test_price
        FROM (
            SELECT m.market_id,
                   c.commodity_id,
                   AVG(p.price_rwf) AS avg_price,
                   MAX(p.price_date) AS latest_price
            FROM markets m
            JOIN clean_wfp_prices p ON p.market_id = m.wfp_market_id
            JOIN commodities c
              ON UPPER(TRIM(c.name)) = UPPER(TRIM(p.commodity))
            WHERE p.price_date >= ADD_MONTHS(TRUNC(SYSDATE), -3)
            GROUP BY m.market_id, c.commodity_id
            ORDER BY latest_price DESC
        )
        WHERE ROWNUM = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            SELECT market_id INTO v_market_id FROM markets WHERE ROWNUM = 1;
            SELECT commodity_id INTO v_commodity_id
            FROM commodities WHERE ROWNUM = 1;
            v_test_price := 100;
    END;

    set_session_role('MARKET_OFFICER');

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
        UPDATE SET target.price_rwf = v_test_price
    WHEN NOT MATCHED THEN
        INSERT (market_id, commodity_id, benchmark_date, price_rwf, recorded_by)
        VALUES (source.market_id, source.commodity_id, source.benchmark_date,
                v_test_price, 'NOT_TRUSTED');

    SELECT recorded_by
    INTO v_recorded_by
    FROM market_price_benchmarks
    WHERE market_id = v_market_id
      AND commodity_id = v_commodity_id
      AND benchmark_date = TRUNC(SYSDATE);
    IF v_recorded_by <> SYS_CONTEXT('USERENV', 'SESSION_USER') THEN
        RAISE_APPLICATION_ERROR(-20974, 'Benchmark recorder was not derived from session identity.');
    END IF;

    SELECT COUNT(*)
    INTO v_row_count
    FROM vw_officer_daily_benchmarks
    WHERE market_id = v_market_id
      AND commodity_id = v_commodity_id
      AND benchmark_date = TRUNC(SYSDATE)
      AND price_rwf = v_test_price;
    IF v_row_count <> 1 THEN
        RAISE_APPLICATION_ERROR(-20970, 'Market officer could not view the daily benchmark.');
    END IF;

    IF agrifin_validation_fns.fn_get_benchmark_price(v_market_id, v_commodity_id)
       <> v_test_price THEN
        RAISE_APPLICATION_ERROR(-20973, 'Current officer benchmark was not used for BR2.');
    END IF;

    set_session_role('SYSTEM_ADMIN');

    INSERT INTO harvests (
        farmer_id, market_id, commodity_id, quantity_kg, price_per_kg,
        harvest_date, season_year, status
    ) VALUES (
        v_other_farmer_id, v_market_id, v_commodity_id, 1000, v_test_price,
        TRUNC(SYSDATE), EXTRACT(YEAR FROM SYSDATE), 'VERIFIED'
    )
    RETURNING harvest_id INTO v_other_harvest_id;

    set_session_role('FARMER', v_farmer_id);

    INSERT INTO harvests (
        farmer_id, market_id, commodity_id, quantity_kg, price_per_kg,
        harvest_date, season_year, status
    ) VALUES (
        v_farmer_id, v_market_id, v_commodity_id, 1000, v_test_price,
        TRUNC(SYSDATE), EXTRACT(YEAR FROM SYSDATE), 'PENDING'
    )
    RETURNING harvest_id INTO v_harvest_id;

    INSERT INTO harvests (
        farmer_id, market_id, commodity_id, quantity_kg, price_per_kg,
        harvest_date, season_year, status
    ) VALUES (
        v_farmer_id, v_market_id, v_commodity_id, 1000, v_test_price * 1.5,
        TRUNC(SYSDATE), EXTRACT(YEAR FROM SYSDATE), 'PENDING'
    )
    RETURNING harvest_id INTO v_deviation_harvest_id;

    SELECT alert_id
    INTO v_alert_id
    FROM price_deviation_alerts
    WHERE harvest_id = v_deviation_harvest_id
      AND resolution = 'PENDING';

    SELECT COUNT(*) INTO v_row_count FROM vw_farmer_harvests;
    IF v_row_count <> 2 THEN
        RAISE_APPLICATION_ERROR(-20991, 'Farmer view did not return only the linked farmer harvest.');
    END IF;

    SELECT COUNT(*)
    INTO v_row_count
    FROM vw_market_prices
    WHERE market_id = v_market_id
      AND commodity_id = v_commodity_id
      AND benchmark_date = TRUNC(SYSDATE)
      AND benchmark_source = 'MARKET_OFFICER';
    IF v_row_count <> 1 THEN
        RAISE_APPLICATION_ERROR(-20969, 'Farmer could not view current market benchmarks.');
    END IF;

    BEGIN
        INSERT INTO harvests (
            farmer_id, market_id, commodity_id, quantity_kg, price_per_kg,
            harvest_date, season_year, status
        ) VALUES (
            v_other_farmer_id, v_market_id, v_commodity_id, 1000, v_test_price,
            TRUNC(SYSDATE), EXTRACT(YEAR FROM SYSDATE), 'PENDING'
        );
        RAISE_APPLICATION_ERROR(-20992, 'Farmer submitted another farmer''s harvest.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = agrifin_constants_pkg.e_unauthorized_action THEN
                DBMS_OUTPUT.PUT_LINE('FARMER PASS: cannot submit another farmer''s harvest.');
            ELSE
                RAISE;
            END IF;
    END;

    BEGIN
        INSERT INTO harvests (
            farmer_id, market_id, commodity_id, quantity_kg, price_per_kg,
            harvest_date, season_year, status
        ) VALUES (
            v_farmer_id, v_market_id, v_commodity_id, 1000, v_test_price,
            TRUNC(SYSDATE), EXTRACT(YEAR FROM SYSDATE), NULL
        );
        RAISE_APPLICATION_ERROR(-20975, 'Farmer bypassed pending review with a null harvest status.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = agrifin_constants_pkg.e_unauthorized_action THEN
                DBMS_OUTPUT.PUT_LINE('FARMER PASS: cannot bypass review using a null harvest status.');
            ELSE
                RAISE;
            END IF;
    END;

    BEGIN
        UPDATE harvests
        SET status = 'VERIFIED'
        WHERE harvest_id = v_harvest_id;
        RAISE_APPLICATION_ERROR(-20993, 'Farmer verified a harvest.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = agrifin_constants_pkg.e_unauthorized_action THEN
                DBMS_OUTPUT.PUT_LINE('FARMER PASS: cannot verify harvests.');
            ELSE
                RAISE;
            END IF;
    END;

    INSERT INTO loans (
        farmer_id, harvest_id, amount_requested, interest_rate, term_months
    ) VALUES (
        v_farmer_id, v_harvest_id, 10, 0, 6
    )
    RETURNING loan_id INTO v_loan_id;

    SELECT COUNT(*) INTO v_row_count FROM vw_farmer_loans;
    IF v_row_count <> 1 THEN
        RAISE_APPLICATION_ERROR(-20994, 'Farmer view did not return the linked farmer loan.');
    END IF;

    BEGIN
        UPDATE loans
        SET status = 'APPROVED'
        WHERE loan_id = v_loan_id;
        RAISE_APPLICATION_ERROR(-20995, 'Farmer approved a loan.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = agrifin_constants_pkg.e_unauthorized_action THEN
                DBMS_OUTPUT.PUT_LINE('FARMER PASS: cannot approve loan applications.');
            ELSE
                RAISE;
            END IF;
    END;

    INSERT INTO loans (
        farmer_id, harvest_id, amount_requested, interest_rate, term_months
    ) VALUES (
        v_farmer_id, v_harvest_id, 10, 0, 6
    )
    RETURNING loan_id INTO v_rejected_loan_id;

    set_session_role('MARKET_OFFICER');

    SELECT COUNT(*) INTO v_row_count FROM vw_pending_harvest_review;
    IF v_row_count <> 2 THEN
        RAISE_APPLICATION_ERROR(-20996, 'Market officer review queue did not include the pending harvest.');
    END IF;

    SELECT COUNT(*) INTO v_row_count
    FROM vw_price_deviation_review
    WHERE alert_id = v_alert_id;
    IF v_row_count <> 1 THEN
        RAISE_APPLICATION_ERROR(-20977, 'Market officer could not review pending price deviations.');
    END IF;

    BEGIN
        UPDATE harvests
        SET status = 'VERIFIED'
        WHERE harvest_id = v_deviation_harvest_id;
        RAISE_APPLICATION_ERROR(-20972, 'Market officer verified an unreviewed outlier.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = agrifin_constants_pkg.e_unauthorized_action THEN
                DBMS_OUTPUT.PUT_LINE('BR2 PASS: outlier cannot be verified before alert resolution.');
            ELSE
                RAISE;
            END IF;
    END;

    UPDATE price_deviation_alerts
    SET resolution = 'APPROVED_EXCEPTION'
    WHERE alert_id = v_alert_id;

    SELECT COUNT(*)
    INTO v_row_count
    FROM price_deviation_alerts
    WHERE alert_id = v_alert_id
      AND reviewed_by = SYS_CONTEXT('USERENV', 'SESSION_USER')
      AND reviewed_at IS NOT NULL;
    IF v_row_count <> 1 THEN
        RAISE_APPLICATION_ERROR(-20971, 'Alert review identity was not recorded.');
    END IF;

    SELECT COUNT(*)
    INTO v_row_count
    FROM transaction_audit
    WHERE table_name = 'PRICE_DEVIATION_ALERTS'
      AND record_id = v_alert_id
      AND action = 'UPDATE'
      AND changed_by = SYS_CONTEXT('USERENV', 'SESSION_USER')
      AND old_values IS NOT NULL
      AND new_values IS NOT NULL
      AND DBMS_LOB.INSTR(new_values, 'APPROVED_EXCEPTION') > 0;
    IF v_row_count <> 1 THEN
        RAISE_APPLICATION_ERROR(-20979, 'Alert resolution was not recorded in the audit trail.');
    END IF;

    UPDATE harvests
    SET status = 'VERIFIED'
    WHERE harvest_id = v_harvest_id;

    UPDATE harvests
    SET status = 'VERIFIED'
    WHERE harvest_id = v_deviation_harvest_id;

    UPDATE loans
    SET status = 'APPROVED',
        amount_approved = 10,
        approved_at = SYSTIMESTAMP
    WHERE loan_id = v_loan_id;

    UPDATE loans
    SET status = 'REJECTED'
    WHERE loan_id = v_rejected_loan_id;

    SELECT COUNT(*) INTO v_row_count
    FROM loans
    WHERE loan_id = v_rejected_loan_id
      AND status = 'REJECTED';
    IF v_row_count <> 1 THEN
        RAISE_APPLICATION_ERROR(-20978, 'Market officer could not reject a loan application.');
    END IF;

    INSERT INTO repayments (
        loan_id, amount, payment_date, payment_method, recorded_by
    ) VALUES (
        v_loan_id, 1, TRUNC(SYSDATE), 'CASH', 'NOT_TRUSTED'
    )
    RETURNING repayment_id INTO v_repayment_id;

    SELECT COUNT(*) INTO v_row_count
    FROM repayments
    WHERE repayment_id = v_repayment_id
      AND recorded_by = SYS_CONTEXT('USERENV', 'SESSION_USER');
    IF v_row_count <> 1 THEN
        RAISE_APPLICATION_ERROR(-20997, 'Repayment recorder was not derived from the session identity.');
    END IF;

    BEGIN
        UPDATE repayments
        SET amount = 2
        WHERE repayment_id = v_repayment_id;
        RAISE_APPLICATION_ERROR(-20998, 'Market officer edited an immutable repayment.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = agrifin_constants_pkg.e_unauthorized_action THEN
                DBMS_OUTPUT.PUT_LINE('MARKET_OFFICER PASS: can verify, approve, and record but not alter transactions.');
            ELSE
                RAISE;
            END IF;
    END;

    BEGIN
        UPDATE system_config
        SET description = description
        WHERE param_name = 'BASE_INTEREST_RATE';
        RAISE_APPLICATION_ERROR(-20999, 'Market officer changed system configuration.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = agrifin_constants_pkg.e_unauthorized_action THEN
                DBMS_OUTPUT.PUT_LINE('MARKET_OFFICER PASS: cannot change system configuration.');
            ELSE
                RAISE;
            END IF;
    END;

    set_session_role('SYSTEM_ADMIN');

    SELECT COUNT(*) INTO v_row_count
    FROM vw_transaction_audit
    WHERE table_name = 'HARVESTS'
      AND record_id = v_harvest_id
      AND action = 'INSERT';
    IF v_row_count <> 1 THEN
        RAISE_APPLICATION_ERROR(-20976, 'System administrator could not review transaction audit records.');
    END IF;

    UPDATE system_config
    SET description = description
    WHERE param_name = 'BASE_INTEREST_RATE';
    IF SQL%ROWCOUNT <> 1 THEN
        RAISE_APPLICATION_ERROR(-20980, 'System administrator could not manage system configuration.');
    END IF;

    IF agrifin_auth_pkg.current_role() <> 'SYSTEM_ADMIN' THEN
        RAISE_APPLICATION_ERROR(-20979, 'Current role lookup returned the wrong role.');
    END IF;

    ROLLBACK TO authorization_test_start;
    DBMS_OUTPUT.PUT_LINE('All role-authorization checks passed; fixture data was rolled back.');
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO authorization_test_start;
        RAISE;
END;
/
