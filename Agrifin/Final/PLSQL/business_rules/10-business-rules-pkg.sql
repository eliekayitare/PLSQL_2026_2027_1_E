CREATE OR REPLACE PACKAGE agrifin_utils_pkg AUTHID DEFINER AS
    FUNCTION fn_calc_max_loan(p_farmer_id IN NUMBER) RETURN NUMBER;

    PROCEDURE validate_harvest_price(
        p_listing_price       IN NUMBER,
        p_wfp_benchmark_price IN NUMBER,
        p_commodity_id        IN NUMBER DEFAULT NULL,
        p_farmer_id           IN NUMBER DEFAULT NULL,
        p_season_code         IN VARCHAR2 DEFAULT NULL
    );

    PROCEDURE validate_loan_request(
        p_farmer_id IN NUMBER,
        p_amount    IN NUMBER
    );

    PROCEDURE validate_interest_rate(p_interest_rate IN NUMBER);

    PROCEDURE get_credit_profile(
        p_farmer_id      IN NUMBER,
        p_credit_score   OUT NUMBER,
        p_interest_rate  OUT NUMBER,
        p_on_time_count  OUT NUMBER,
        p_late_count     OUT NUMBER,
        p_default_count  OUT NUMBER
    );

    PROCEDURE create_harvest(
        p_farmer_id           IN NUMBER,
        p_commodity_id        IN NUMBER,
        p_season_code         IN VARCHAR2,
        p_harvest_date        IN DATE,
        p_quantity_kg         IN NUMBER,
        p_listing_price       IN NUMBER,
        p_wfp_benchmark_price IN NUMBER,
        p_harvest_id          OUT NUMBER
    );

    PROCEDURE apply_for_loan(
        p_farmer_id     IN NUMBER,
        p_amount        IN NUMBER,
        p_interest_rate IN NUMBER,
        p_loan_id       OUT NUMBER
    );

    PROCEDURE apply_for_loan(
        p_farmer_id          IN NUMBER,
        p_amount             IN NUMBER,
        p_interest_rate      IN NUMBER,
        p_loan_purpose       IN VARCHAR2,
        p_target_commodity_id IN NUMBER,
        p_loan_id            OUT NUMBER
    );

    PROCEDURE apply_for_loan(
        p_farmer_id            IN NUMBER,
        p_amount               IN NUMBER,
        p_loan_purpose         IN VARCHAR2,
        p_target_commodity_id  IN NUMBER,
        p_repayment_term_months IN NUMBER,
        p_loan_id              OUT NUMBER,
        p_interest_rate        OUT NUMBER
    );
END agrifin_utils_pkg;
/

CREATE OR REPLACE PACKAGE BODY agrifin_utils_pkg AS
    PROCEDURE calculate_credit_metrics(
        p_farmer_id      IN NUMBER,
        p_credit_score   OUT NUMBER,
        p_interest_rate  OUT NUMBER,
        p_on_time_count  OUT NUMBER,
        p_late_count     OUT NUMBER,
        p_default_count  OUT NUMBER
    ) IS
        l_base_rate       credit_risk_policy.base_interest_rate_pct%TYPE;
        l_late_premium    credit_risk_policy.late_payment_premium_pct%TYPE;
        l_default_premium credit_risk_policy.default_premium_pct%TYPE;
        l_max_rate        credit_risk_policy.maximum_interest_rate_pct%TYPE;
        l_grace_days      credit_risk_policy.grace_period_days%TYPE;
        l_score           NUMBER;
    BEGIN
        SELECT base_interest_rate_pct,
               late_payment_premium_pct,
               default_premium_pct,
               maximum_interest_rate_pct,
               grace_period_days
        INTO l_base_rate,
             l_late_premium,
             l_default_premium,
             l_max_rate,
             l_grace_days
        FROM credit_risk_policy
        WHERE policy_id = 1;

        SELECT
            NVL(SUM(CASE
                WHEN total_paid >= expected_amount
                 AND paid_by_due_date >= expected_amount THEN 1
                ELSE 0
            END), 0),
            NVL(SUM(CASE
                WHEN total_paid >= expected_amount
                 AND paid_by_due_date < expected_amount THEN 1
                ELSE 0
            END), 0),
            NVL(SUM(CASE
                WHEN total_paid < expected_amount
                 AND due_date < TRUNC(SYSDATE) - l_grace_days THEN 1
                ELSE 0
            END), 0)
        INTO p_on_time_count, p_late_count, p_default_count
        FROM (
            SELECT s.schedule_id,
                   s.expected_amount,
                   s.due_date,
                   NVL(SUM(a.amount_allocated), 0) AS total_paid,
                   NVL(SUM(CASE
                       WHEN r.payment_date <= s.due_date
                       THEN a.amount_allocated
                       ELSE 0
                   END), 0) AS paid_by_due_date
            FROM loan_repayment_schedules s
            JOIN loans l ON l.loan_id = s.loan_id
            LEFT JOIN loan_repayment_allocations a
              ON a.schedule_id = s.schedule_id
            LEFT JOIN repayments r ON r.repayment_id = a.repayment_id
            WHERE l.farmer_id = p_farmer_id
            GROUP BY s.schedule_id, s.expected_amount, s.due_date
        );

        l_score := 650
            + (p_on_time_count * 10)
            - (p_late_count * 15)
            - (p_default_count * 50);
        p_credit_score := LEAST(850, GREATEST(300, l_score));
        p_interest_rate := LEAST(
            l_max_rate,
            ROUND(
                l_base_rate
                    + (p_late_count * l_late_premium)
                    + (p_default_count * l_default_premium),
                2
            )
        );
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Credit-risk policy is not configured.'
            );
    END calculate_credit_metrics;

    FUNCTION calc_max_loan_core(p_farmer_id IN NUMBER) RETURN NUMBER IS
        l_season_count       PLS_INTEGER;
        l_benchmark_value    NUMBER;
        l_farmer_count       PLS_INTEGER;
    BEGIN
        SELECT COUNT(*)
        INTO l_farmer_count
        FROM farmers
        WHERE farmer_id = p_farmer_id;

        IF l_farmer_count = 0 THEN
            agrifin_exceptions_pkg.raise_error(-20002);
        END IF;

        SELECT
            COUNT(DISTINCT rs.season_code),
            NVL(SUM(h.quantity_kg * h.wfp_benchmark_price), 0)
        INTO
            l_season_count,
            l_benchmark_value
        FROM (
            SELECT
                season_code,
                season_start_date,
                season_end_date,
                ROW_NUMBER() OVER (
                    ORDER BY season_start_date DESC
                ) AS season_rank
            FROM harvest_seasons
        ) rs
        JOIN harvests h
          ON h.season_code = rs.season_code
         AND h.harvest_date BETWEEN rs.season_start_date AND rs.season_end_date
        WHERE rs.season_rank <= 2
          AND h.farmer_id = p_farmer_id
          AND h.wfp_benchmark_price IS NOT NULL;

        IF l_season_count < 2 THEN
            agrifin_exceptions_pkg.raise_error(
                -20006,
                'Benchmarked harvests are required in both of the two latest configured seasons.'
            );
        END IF;

        RETURN ROUND(l_benchmark_value * 0.50, 2);
    END calc_max_loan_core;

    FUNCTION fn_calc_max_loan(p_farmer_id IN NUMBER) RETURN NUMBER IS
    BEGIN
        agrifin_auth_pkg.require_farmer_access(p_farmer_id);
        agrifin_auth_pkg.validate_farmer_active(p_farmer_id);

        RETURN calc_max_loan_core(p_farmer_id);
    END fn_calc_max_loan;

    PROCEDURE log_harvest_price_deviation(
        p_farmer_id           IN NUMBER,
        p_commodity_id        IN NUMBER,
        p_season_code         IN VARCHAR2,
        p_listing_price       IN NUMBER,
        p_wfp_benchmark_price IN NUMBER
    ) IS
        PRAGMA AUTONOMOUS_TRANSACTION;
        l_actor_username app_users.username%TYPE;
    BEGIN
        l_actor_username := SYS_CONTEXT('USERENV', 'SESSION_USER');
        IF agrifin_auth_pkg.is_session_valid THEN
            SELECT username
            INTO l_actor_username
            FROM app_users
            WHERE app_user_id = agrifin_auth_pkg.get_current_user_id;
        END IF;

        INSERT INTO harvest_price_deviation_log (
            farmer_id,
            commodity_id,
            season_code,
            listing_price_rwf,
            benchmark_price_rwf,
            deviation_pct,
            actor_username
        )
        VALUES (
            p_farmer_id,
            p_commodity_id,
            p_season_code,
            p_listing_price,
            p_wfp_benchmark_price,
            ROUND(
                (p_listing_price - p_wfp_benchmark_price)
                    / p_wfp_benchmark_price * 100,
                2
            ),
            l_actor_username
        );
        COMMIT;
    END log_harvest_price_deviation;

    PROCEDURE validate_harvest_price(
        p_listing_price       IN NUMBER,
        p_wfp_benchmark_price IN NUMBER,
        p_commodity_id        IN NUMBER DEFAULT NULL,
        p_farmer_id           IN NUMBER DEFAULT NULL,
        p_season_code         IN VARCHAR2 DEFAULT NULL
    ) IS
        l_minimum_price NUMBER;
        l_maximum_price NUMBER;
    BEGIN
        IF p_listing_price IS NULL THEN
            RETURN;
        END IF;

        IF p_commodity_id IS NOT NULL THEN
            BEGIN
                SELECT minimum_price_rwf, maximum_price_rwf
                INTO l_minimum_price, l_maximum_price
                FROM commodity_price_policies
                WHERE commodity_id = p_commodity_id;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    l_minimum_price := NULL;
                    l_maximum_price := NULL;
            END;
        END IF;

        IF l_minimum_price IS NOT NULL THEN
            IF p_listing_price < l_minimum_price
                OR p_listing_price > l_maximum_price
            THEN
                agrifin_exceptions_pkg.raise_error(
                    -20003,
                    'Listing price must be within the administrator price guide.'
                );
            END IF;
            RETURN;
        END IF;

        IF p_wfp_benchmark_price IS NULL THEN
            agrifin_exceptions_pkg.raise_error(-20004);
        END IF;

        IF p_listing_price < p_wfp_benchmark_price * 0.80
            OR p_listing_price > p_wfp_benchmark_price * 1.20
        THEN
            IF p_farmer_id IS NOT NULL
                AND p_commodity_id IS NOT NULL
                AND p_season_code IS NOT NULL
            THEN
                log_harvest_price_deviation(
                    p_farmer_id,
                    p_commodity_id,
                    p_season_code,
                    p_listing_price,
                    p_wfp_benchmark_price
                );
            END IF;
            agrifin_exceptions_pkg.raise_error(-20003);
        END IF;
    END validate_harvest_price;

    PROCEDURE validate_loan_request(
        p_farmer_id IN NUMBER,
        p_amount    IN NUMBER
    ) IS
        l_max_loan NUMBER;
    BEGIN
        l_max_loan := calc_max_loan_core(p_farmer_id);

        IF p_amount > l_max_loan THEN
            agrifin_exceptions_pkg.raise_error(
                -20005,
                'Requested amount exceeds the calculated maximum of ' ||
                    TO_CHAR(l_max_loan, 'FM999999999999990D00',
                        'NLS_NUMERIC_CHARACTERS=''.,''') || ' RWF.'
            );
        END IF;
    END validate_loan_request;

    PROCEDURE validate_interest_rate(p_interest_rate IN NUMBER) IS
        l_maximum_rate credit_risk_policy.maximum_interest_rate_pct%TYPE;
    BEGIN
        SELECT maximum_interest_rate_pct
        INTO l_maximum_rate
        FROM credit_risk_policy
        WHERE policy_id = 1;

        IF p_interest_rate IS NULL
           OR p_interest_rate < 0
           OR p_interest_rate > l_maximum_rate
        THEN
            agrifin_exceptions_pkg.raise_error(-20007);
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Credit-risk policy is not configured.'
            );
    END validate_interest_rate;

    PROCEDURE get_credit_profile(
        p_farmer_id      IN NUMBER,
        p_credit_score   OUT NUMBER,
        p_interest_rate  OUT NUMBER,
        p_on_time_count  OUT NUMBER,
        p_late_count     OUT NUMBER,
        p_default_count  OUT NUMBER
    ) IS
    BEGIN
        IF agrifin_auth_pkg.has_role('FARMER') THEN
            agrifin_auth_pkg.require_farmer_access(p_farmer_id);
        ELSIF NOT agrifin_auth_pkg.has_role('MARKET_OFFICER')
           AND NOT agrifin_auth_pkg.has_role('SYSTEM_ADMIN')
        THEN
            agrifin_exceptions_pkg.raise_error(-20009);
        END IF;
        calculate_credit_metrics(
            p_farmer_id,
            p_credit_score,
            p_interest_rate,
            p_on_time_count,
            p_late_count,
            p_default_count
        );
    END get_credit_profile;

    PROCEDURE create_harvest(
        p_farmer_id           IN NUMBER,
        p_commodity_id        IN NUMBER,
        p_season_code         IN VARCHAR2,
        p_harvest_date        IN DATE,
        p_quantity_kg         IN NUMBER,
        p_listing_price       IN NUMBER,
        p_wfp_benchmark_price IN NUMBER,
        p_harvest_id          OUT NUMBER
    ) IS
    BEGIN
        agrifin_auth_pkg.require_role('FARMER');
        agrifin_auth_pkg.require_farmer_access(p_farmer_id);
        agrifin_auth_pkg.validate_farmer_active(p_farmer_id);

        INSERT INTO harvests (
            farmer_id,
            commodity_id,
            season_code,
            harvest_date,
            quantity_kg,
            listing_price,
            wfp_benchmark_price
        )
        VALUES (
            p_farmer_id,
            p_commodity_id,
            p_season_code,
            p_harvest_date,
            p_quantity_kg,
            p_listing_price,
            p_wfp_benchmark_price
        )
        RETURNING harvest_id INTO p_harvest_id;
    END create_harvest;

    PROCEDURE apply_for_loan(
        p_farmer_id     IN NUMBER,
        p_amount        IN NUMBER,
        p_interest_rate IN NUMBER,
        p_loan_id       OUT NUMBER
    ) IS
    BEGIN
        apply_for_loan(
            p_farmer_id,
            p_amount,
            p_interest_rate,
            NULL,
            NULL,
            p_loan_id
        );
    END apply_for_loan;

    PROCEDURE apply_for_loan(
        p_farmer_id           IN NUMBER,
        p_amount              IN NUMBER,
        p_interest_rate       IN NUMBER,
        p_loan_purpose        IN VARCHAR2,
        p_target_commodity_id IN NUMBER,
        p_loan_id             OUT NUMBER
    ) IS
        l_credit_score NUMBER;
        l_interest_rate NUMBER;
        l_on_time_count NUMBER;
        l_late_count NUMBER;
        l_default_count NUMBER;
    BEGIN
        agrifin_auth_pkg.require_role('FARMER');
        agrifin_auth_pkg.require_farmer_access(p_farmer_id);
        agrifin_auth_pkg.validate_farmer_active(p_farmer_id);
        validate_interest_rate(p_interest_rate);
        get_credit_profile(
            p_farmer_id,
            l_credit_score,
            l_interest_rate,
            l_on_time_count,
            l_late_count,
            l_default_count
        );
        IF ROUND(p_interest_rate, 2) <> l_interest_rate THEN
            agrifin_exceptions_pkg.raise_error(
                -20007,
                'Interest rate is calculated from the current credit profile.'
            );
        END IF;
        apply_for_loan(
            p_farmer_id,
            p_amount,
            p_loan_purpose,
            p_target_commodity_id,
            12,
            p_loan_id,
            l_interest_rate
        );
    END apply_for_loan;

    PROCEDURE apply_for_loan(
        p_farmer_id             IN NUMBER,
        p_amount                IN NUMBER,
        p_loan_purpose          IN VARCHAR2,
        p_target_commodity_id   IN NUMBER,
        p_repayment_term_months IN NUMBER,
        p_loan_id               OUT NUMBER,
        p_interest_rate         OUT NUMBER
    ) IS
        l_credit_score NUMBER;
        l_on_time_count NUMBER;
        l_late_count NUMBER;
        l_default_count NUMBER;
    BEGIN
        agrifin_auth_pkg.require_role('FARMER');
        agrifin_auth_pkg.require_farmer_access(p_farmer_id);
        agrifin_auth_pkg.validate_farmer_active(p_farmer_id);
        IF p_amount IS NULL OR p_amount <= 0
           OR p_repayment_term_months IS NULL
           OR p_repayment_term_months NOT BETWEEN 1 AND 36
           OR (p_loan_purpose IS NOT NULL AND LENGTH(TRIM(p_loan_purpose)) > 1000)
        THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'A positive amount, a 1-36 month repayment term, and a valid purpose are required.'
            );
        END IF;
        calculate_credit_metrics(
            p_farmer_id,
            l_credit_score,
            p_interest_rate,
            l_on_time_count,
            l_late_count,
            l_default_count
        );
        validate_loan_request(p_farmer_id, p_amount);

        INSERT INTO loans (
            farmer_id,
            amount,
            interest_rate,
            loan_purpose,
            target_commodity_id,
            repayment_term_months
        )
        VALUES (
            p_farmer_id,
            p_amount,
            p_interest_rate,
            TRIM(p_loan_purpose),
            p_target_commodity_id,
            p_repayment_term_months
        )
        RETURNING loan_id INTO p_loan_id;

        INSERT INTO farmer_credit_score_history (
            farmer_id, credit_score, reason, loan_id
        )
        VALUES (
            p_farmer_id,
            l_credit_score,
            'Loan application assessment',
            p_loan_id
        );
    END apply_for_loan;
END agrifin_utils_pkg;
/

CREATE OR REPLACE PACKAGE agrifin_audit_pkg AUTHID DEFINER AS
    PROCEDURE log_change(
        p_table_name IN VARCHAR2,
        p_action     IN VARCHAR2,
        p_old_values IN CLOB,
        p_new_values IN CLOB
    );
END agrifin_audit_pkg;
/

CREATE OR REPLACE PACKAGE BODY agrifin_audit_pkg AS
    PROCEDURE log_change(
        p_table_name IN VARCHAR2,
        p_action     IN VARCHAR2,
        p_old_values IN CLOB,
        p_new_values IN CLOB
    ) IS
        PRAGMA AUTONOMOUS_TRANSACTION;
        l_changed_by transaction_audit.changed_by%TYPE;
        l_error      VARCHAR2(450);
    BEGIN
        l_changed_by := SYS_CONTEXT('USERENV', 'SESSION_USER');

        IF agrifin_auth_pkg.is_session_valid THEN
            SELECT u.username
            INTO l_changed_by
            FROM app_sessions s
            JOIN app_users u ON u.app_user_id = s.app_user_id
            WHERE s.session_token_hash = HEXTORAW(
                SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER')
            );
        END IF;

        INSERT INTO transaction_audit (
            table_name,
            action,
            old_values,
            new_values,
            changed_by,
            changed_at
        )
        VALUES (
            p_table_name,
            p_action,
            p_old_values,
            p_new_values,
            l_changed_by,
            SYSTIMESTAMP
        );

        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            l_error := SUBSTR(SQLERRM, 1, 450);
            ROLLBACK;
            agrifin_exceptions_pkg.raise_error(-20010, l_error);
    END log_change;
END agrifin_audit_pkg;
/
