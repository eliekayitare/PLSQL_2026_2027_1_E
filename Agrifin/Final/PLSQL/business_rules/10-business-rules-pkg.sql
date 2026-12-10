CREATE OR REPLACE PACKAGE agrifin_utils_pkg AUTHID DEFINER AS
    FUNCTION fn_calc_max_loan(p_farmer_id IN NUMBER) RETURN NUMBER;

    PROCEDURE validate_harvest_price(
        p_listing_price       IN NUMBER,
        p_wfp_benchmark_price IN NUMBER,
        p_commodity_id        IN NUMBER DEFAULT NULL
    );

    PROCEDURE validate_loan_request(
        p_farmer_id IN NUMBER,
        p_amount    IN NUMBER
    );

    PROCEDURE validate_interest_rate(p_interest_rate IN NUMBER);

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
END agrifin_utils_pkg;
/

CREATE OR REPLACE PACKAGE BODY agrifin_utils_pkg AS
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

    PROCEDURE validate_harvest_price(
        p_listing_price       IN NUMBER,
        p_wfp_benchmark_price IN NUMBER,
        p_commodity_id        IN NUMBER DEFAULT NULL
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
    BEGIN
        IF p_interest_rate > 15 THEN
            agrifin_exceptions_pkg.raise_error(-20007);
        END IF;
    END validate_interest_rate;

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
    BEGIN
        agrifin_auth_pkg.require_role('FARMER');
        agrifin_auth_pkg.require_farmer_access(p_farmer_id);
        agrifin_auth_pkg.validate_farmer_active(p_farmer_id);
        IF p_loan_purpose IS NOT NULL AND LENGTH(TRIM(p_loan_purpose)) > 1000 THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Loan purpose must not exceed 1000 characters.'
            );
        END IF;
        validate_interest_rate(p_interest_rate);
        validate_loan_request(p_farmer_id, p_amount);

        INSERT INTO loans (
            farmer_id,
            amount,
            interest_rate,
            loan_purpose,
            target_commodity_id
        )
        VALUES (
            p_farmer_id,
            p_amount,
            p_interest_rate,
            TRIM(p_loan_purpose),
            p_target_commodity_id
        )
        RETURNING loan_id INTO p_loan_id;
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
