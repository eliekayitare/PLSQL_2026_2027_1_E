CREATE OR REPLACE PACKAGE agrifin_admin_pkg AUTHID DEFINER AS
    PROCEDURE create_app_user(
        p_username      IN VARCHAR2,
        p_password_hash IN VARCHAR2,
        p_farmer_id     IN NUMBER,
        p_role_name     IN VARCHAR2,
        p_app_user_id   OUT NUMBER
    );

    PROCEDURE create_farmer_account(
        p_name          IN VARCHAR2,
        p_district_id   IN NUMBER,
        p_username      IN VARCHAR2,
        p_password_hash IN VARCHAR2,
        p_farmer_id     OUT NUMBER,
        p_app_user_id   OUT NUMBER
    );

    PROCEDURE set_user_status(
        p_app_user_id IN NUMBER,
        p_status      IN VARCHAR2
    );

    PROCEDURE set_user_role(
        p_app_user_id IN NUMBER,
        p_role_name   IN VARCHAR2,
        p_is_active   IN CHAR
    );

    PROCEDURE reset_user_password(
        p_app_user_id   IN NUMBER,
        p_password_hash IN VARCHAR2
    );

    PROCEDURE rename_app_username(
        p_app_user_id IN NUMBER,
        p_username    IN VARCHAR2
    );

    PROCEDURE update_app_credentials(
        p_app_user_id   IN NUMBER,
        p_username      IN VARCHAR2,
        p_password_hash IN VARCHAR2
    );

    PROCEDURE create_harvest_season(
        p_season_code IN VARCHAR2,
        p_start_date  IN DATE,
        p_end_date    IN DATE
    );

    PROCEDURE rename_harvest_season(
        p_old_season_code IN VARCHAR2,
        p_new_season_code IN VARCHAR2
    );

    PROCEDURE set_commodity_price_policy(
        p_commodity_id      IN NUMBER,
        p_minimum_price_rwf IN NUMBER,
        p_agreed_price_rwf  IN NUMBER,
        p_maximum_price_rwf IN NUMBER
    );

    PROCEDURE get_credit_risk_policy(
        p_base_interest_rate_pct OUT NUMBER,
        p_late_payment_premium_pct OUT NUMBER,
        p_default_premium_pct OUT NUMBER,
        p_maximum_interest_rate_pct OUT NUMBER,
        p_grace_period_days OUT NUMBER
    );

    PROCEDURE set_credit_risk_policy(
        p_base_interest_rate_pct IN NUMBER,
        p_late_payment_premium_pct IN NUMBER,
        p_default_premium_pct IN NUMBER,
        p_maximum_interest_rate_pct IN NUMBER,
        p_grace_period_days IN NUMBER
    );
END agrifin_admin_pkg;
/

CREATE OR REPLACE PACKAGE BODY agrifin_admin_pkg AS
    FUNCTION current_username RETURN VARCHAR2 IS
        l_username app_users.username%TYPE;
    BEGIN
        SELECT username
        INTO l_username
        FROM app_users
        WHERE app_user_id = agrifin_auth_pkg.get_current_user_id;

        RETURN l_username;
    END current_username;

    PROCEDURE require_admin IS
    BEGIN
        agrifin_auth_pkg.require_role('SYSTEM_ADMIN');
    END require_admin;

    PROCEDURE ensure_last_admin_remains(p_app_user_id IN NUMBER) IS
        l_active_admin_count PLS_INTEGER;
    BEGIN
        SELECT COUNT(DISTINCT u.app_user_id)
        INTO l_active_admin_count
        FROM app_users u
        JOIN app_user_roles ur ON ur.app_user_id = u.app_user_id
        JOIN app_roles r ON r.role_id = ur.role_id
        WHERE u.status = 'ACTIVE'
          AND ur.is_active = 'Y'
          AND r.role_name = 'SYSTEM_ADMIN'
          AND u.app_user_id <> p_app_user_id;

        IF l_active_admin_count = 0 THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'At least one other active System Admin must remain.'
            );
        END IF;
    END ensure_last_admin_remains;

    PROCEDURE create_app_user(
        p_username      IN VARCHAR2,
        p_password_hash IN VARCHAR2,
        p_farmer_id     IN NUMBER,
        p_role_name     IN VARCHAR2,
        p_app_user_id   OUT NUMBER
    ) IS
        l_role_id app_roles.role_id%TYPE;
        l_farmer_status farmers.status%TYPE;
        l_role_name app_roles.role_name%TYPE := UPPER(TRIM(p_role_name));
    BEGIN
        require_admin;

        IF p_username IS NULL
           OR NOT REGEXP_LIKE(TRIM(p_username), '^[A-Za-z0-9._-]{3,100}$')
           OR p_password_hash IS NULL
           OR LENGTH(p_password_hash) > 255
        THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'A valid username and encoded password hash are required.'
            );
        END IF;

        IF l_role_name = 'FARMER' THEN
            IF p_farmer_id IS NULL THEN
                agrifin_exceptions_pkg.raise_error(
                    -20009,
                    'A farmer login must be linked to a farmer record.'
                );
            END IF;
            SELECT status
            INTO l_farmer_status
            FROM farmers
            WHERE farmer_id = p_farmer_id
            FOR UPDATE;
            IF l_farmer_status <> 'ACTIVE' THEN
                agrifin_exceptions_pkg.raise_error(
                    -20001,
                    'Only an active farmer can receive a login.'
                );
            END IF;
        ELSIF p_farmer_id IS NOT NULL THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Staff logins cannot be linked to a farmer record.'
            );
        END IF;

        SELECT role_id
        INTO l_role_id
        FROM app_roles
        WHERE role_name = l_role_name;

        INSERT INTO app_users (username, password_hash, farmer_id)
        VALUES (TRIM(p_username), p_password_hash, p_farmer_id)
        RETURNING app_user_id INTO p_app_user_id;

        INSERT INTO app_user_roles (app_user_id, role_id, is_active)
        VALUES (p_app_user_id, l_role_id, 'Y');

        IF l_role_name = 'FARMER' THEN
            MERGE INTO farmer_pseudonyms target
            USING (SELECT p_farmer_id AS farmer_id FROM dual) source
               ON (target.farmer_id = source.farmer_id)
            WHEN NOT MATCHED THEN
                INSERT (farmer_id) VALUES (source.farmer_id);
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'The requested farmer or application role was not found.'
            );
    END create_app_user;

    PROCEDURE create_farmer_account(
        p_name          IN VARCHAR2,
        p_district_id   IN NUMBER,
        p_username      IN VARCHAR2,
        p_password_hash IN VARCHAR2,
        p_farmer_id     OUT NUMBER,
        p_app_user_id   OUT NUMBER
    ) IS
    BEGIN
        require_admin;
        IF p_name IS NULL OR LENGTH(TRIM(p_name)) > 200 THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'A farmer display name is required.'
            );
        END IF;

        INSERT INTO farmers (name, district_id, status)
        VALUES (TRIM(p_name), p_district_id, 'ACTIVE')
        RETURNING farmer_id INTO p_farmer_id;

        create_app_user(
            p_username,
            p_password_hash,
            p_farmer_id,
            'FARMER',
            p_app_user_id
        );
    END create_farmer_account;

    PROCEDURE set_user_status(
        p_app_user_id IN NUMBER,
        p_status      IN VARCHAR2
    ) IS
        l_status app_users.status%TYPE := UPPER(TRIM(p_status));
        l_is_admin PLS_INTEGER;
    BEGIN
        require_admin;
        IF l_status IS NULL OR l_status NOT IN ('ACTIVE', 'INACTIVE') THEN
            agrifin_exceptions_pkg.raise_error(-20009, 'Invalid account status.');
        END IF;

        IF l_status = 'INACTIVE' THEN
            SELECT COUNT(*)
            INTO l_is_admin
            FROM app_users u
            JOIN app_user_roles ur ON ur.app_user_id = u.app_user_id
            JOIN app_roles r ON r.role_id = ur.role_id
            WHERE u.app_user_id = p_app_user_id
              AND u.status = 'ACTIVE'
              AND ur.is_active = 'Y'
              AND r.role_name = 'SYSTEM_ADMIN';
            IF l_is_admin > 0 THEN
                ensure_last_admin_remains(p_app_user_id);
            END IF;
        END IF;

        UPDATE app_users
        SET status = l_status
        WHERE app_user_id = p_app_user_id;

        IF SQL%ROWCOUNT = 0 THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Application user was not found.'
            );
        END IF;

        IF l_status = 'INACTIVE' THEN
            UPDATE app_sessions
            SET revoked_at = SYSTIMESTAMP
            WHERE app_user_id = p_app_user_id
              AND revoked_at IS NULL;
        END IF;
    END set_user_status;

    PROCEDURE set_user_role(
        p_app_user_id IN NUMBER,
        p_role_name   IN VARCHAR2,
        p_is_active   IN CHAR
    ) IS
        l_role_id app_roles.role_id%TYPE;
        l_role_name app_roles.role_name%TYPE := UPPER(TRIM(p_role_name));
        l_active CHAR(1) := UPPER(TRIM(p_is_active));
        l_farmer_id app_users.farmer_id%TYPE;
        l_farmer_status farmers.status%TYPE;
    BEGIN
        require_admin;
        IF l_active NOT IN ('Y', 'N') THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Role assignment state must be Y or N.'
            );
        END IF;

        SELECT role_id
        INTO l_role_id
        FROM app_roles
        WHERE role_name = l_role_name;

        IF l_role_name = 'FARMER' AND l_active = 'Y' THEN
            SELECT farmer_id
            INTO l_farmer_id
            FROM app_users
            WHERE app_user_id = p_app_user_id;

            IF l_farmer_id IS NULL THEN
                agrifin_exceptions_pkg.raise_error(
                    -20009,
                    'A FARMER role requires a linked farmer record.'
                );
            END IF;

            SELECT status
            INTO l_farmer_status
            FROM farmers
            WHERE farmer_id = l_farmer_id;
            IF l_farmer_status <> 'ACTIVE' THEN
                agrifin_exceptions_pkg.raise_error(
                    -20001,
                    'An inactive farmer cannot receive an active FARMER role.'
                );
            END IF;
        END IF;

        IF l_role_name = 'SYSTEM_ADMIN' AND l_active = 'N' THEN
            ensure_last_admin_remains(p_app_user_id);
        END IF;

        UPDATE app_user_roles
        SET is_active = l_active
        WHERE app_user_id = p_app_user_id
          AND role_id = l_role_id;

        IF SQL%ROWCOUNT = 0 AND l_active = 'Y' THEN
            INSERT INTO app_user_roles (app_user_id, role_id, is_active)
            VALUES (p_app_user_id, l_role_id, 'Y');
        ELSIF SQL%ROWCOUNT = 0 THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'The requested application user or role assignment was not found.'
            );
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'The requested application user or role was not found.'
            );
    END set_user_role;

    PROCEDURE reset_user_password(
        p_app_user_id   IN NUMBER,
        p_password_hash IN VARCHAR2
    ) IS
        l_user_count PLS_INTEGER;
    BEGIN
        require_admin;
        IF p_app_user_id IS NULL
           OR p_password_hash IS NULL
           OR LENGTH(p_password_hash) > 255
        THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'A valid application user and encoded password hash are required.'
            );
        END IF;

        SELECT COUNT(*)
        INTO l_user_count
        FROM app_users
        WHERE app_user_id = p_app_user_id;

        IF l_user_count = 0 THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'The requested application user was not found.'
            );
        END IF;

        UPDATE app_users
        SET password_hash = p_password_hash
        WHERE app_user_id = p_app_user_id;

        UPDATE app_sessions
        SET revoked_at = SYSTIMESTAMP
        WHERE app_user_id = p_app_user_id
          AND revoked_at IS NULL;
    END reset_user_password;

    PROCEDURE rename_app_username(
        p_app_user_id IN NUMBER,
        p_username    IN VARCHAR2
    ) IS
        l_existing_count PLS_INTEGER;
        l_user_count PLS_INTEGER;
    BEGIN
        require_admin;
        IF p_app_user_id IS NULL
           OR p_username IS NULL
           OR NOT REGEXP_LIKE(TRIM(p_username), '^[A-Za-z0-9._-]{3,100}$')
        THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'A valid application user ID and username are required.'
            );
        END IF;

        SELECT COUNT(*)
        INTO l_user_count
        FROM app_users
        WHERE app_user_id = p_app_user_id;
        IF l_user_count = 0 THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'The requested application user was not found.'
            );
        END IF;

        SELECT COUNT(*)
        INTO l_existing_count
        FROM app_users
        WHERE UPPER(username) = UPPER(TRIM(p_username))
          AND app_user_id <> p_app_user_id;
        IF l_existing_count > 0 THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'That application username is already in use.'
            );
        END IF;

        UPDATE app_users
        SET username = TRIM(p_username)
        WHERE app_user_id = p_app_user_id;

        UPDATE app_sessions
        SET revoked_at = SYSTIMESTAMP
        WHERE app_user_id = p_app_user_id
          AND revoked_at IS NULL;
    END rename_app_username;

    PROCEDURE update_app_credentials(
        p_app_user_id   IN NUMBER,
        p_username      IN VARCHAR2,
        p_password_hash IN VARCHAR2
    ) IS
        l_existing_count PLS_INTEGER;
        l_user_count PLS_INTEGER;
    BEGIN
        require_admin;
        IF p_app_user_id IS NULL
           OR p_username IS NULL
           OR NOT REGEXP_LIKE(TRIM(p_username), '^[A-Za-z0-9._-]{3,100}$')
           OR p_password_hash IS NULL
           OR LENGTH(p_password_hash) > 255
        THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'A valid username, password hash, and application user ID are required.'
            );
        END IF;

        SELECT COUNT(*)
        INTO l_user_count
        FROM app_users
        WHERE app_user_id = p_app_user_id;
        IF l_user_count = 0 THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'The requested application user was not found.'
            );
        END IF;

        SELECT COUNT(*)
        INTO l_existing_count
        FROM app_users
        WHERE UPPER(username) = UPPER(TRIM(p_username))
          AND app_user_id <> p_app_user_id;
        IF l_existing_count > 0 THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'That application username is already in use.'
            );
        END IF;

        UPDATE app_users
        SET username = TRIM(p_username),
            password_hash = p_password_hash
        WHERE app_user_id = p_app_user_id;

        UPDATE app_sessions
        SET revoked_at = SYSTIMESTAMP
        WHERE app_user_id = p_app_user_id
          AND revoked_at IS NULL;
    END update_app_credentials;

    PROCEDURE create_harvest_season(
        p_season_code IN VARCHAR2,
        p_start_date  IN DATE,
        p_end_date    IN DATE
    ) IS
        l_overlapping_seasons PLS_INTEGER;
    BEGIN
        require_admin;
        IF p_season_code IS NULL
           OR NOT REGEXP_LIKE(TRIM(p_season_code), '^[A-Za-z0-9._-]{1,20}$')
           OR p_start_date IS NULL
           OR p_end_date IS NULL
           OR TRUNC(p_end_date) <= TRUNC(p_start_date)
        THEN
            agrifin_exceptions_pkg.raise_error(-20009, 'Invalid harvest season details.');
        END IF;

        LOCK TABLE harvest_seasons IN EXCLUSIVE MODE;
        SELECT COUNT(*)
        INTO l_overlapping_seasons
        FROM harvest_seasons
        WHERE TRUNC(p_start_date) <= season_end_date
          AND TRUNC(p_end_date) >= season_start_date;

        IF l_overlapping_seasons > 0 THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Harvest season dates cannot overlap an existing season.'
            );
        END IF;

        INSERT INTO harvest_seasons (
            season_code, season_start_date, season_end_date
        )
        VALUES (
            TRIM(p_season_code), TRUNC(p_start_date), TRUNC(p_end_date)
        );
    END create_harvest_season;

    PROCEDURE rename_harvest_season(
        p_old_season_code IN VARCHAR2,
        p_new_season_code IN VARCHAR2
    ) IS
        l_start_date harvest_seasons.season_start_date%TYPE;
        l_end_date harvest_seasons.season_end_date%TYPE;
        l_existing_count PLS_INTEGER;
        l_temporary_start DATE := DATE '0001-01-01';
    BEGIN
        require_admin;
        IF p_old_season_code IS NULL
           OR p_new_season_code IS NULL
           OR NOT REGEXP_LIKE(TRIM(p_new_season_code), '^[A-Za-z0-9._-]{1,20}$')
           OR TRIM(p_old_season_code) = TRIM(p_new_season_code)
        THEN
            agrifin_exceptions_pkg.raise_error(-20009, 'Invalid harvest season code.');
        END IF;

        LOCK TABLE harvest_seasons IN EXCLUSIVE MODE;
        SELECT season_start_date, season_end_date
        INTO l_start_date, l_end_date
        FROM harvest_seasons
        WHERE season_code = TRIM(p_old_season_code)
        FOR UPDATE;

        SELECT COUNT(*)
        INTO l_existing_count
        FROM harvest_seasons
        WHERE season_code = TRIM(p_new_season_code);
        IF l_existing_count > 0 THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'The new harvest season code is already in use.'
            );
        END IF;

        LOOP
            SELECT COUNT(*)
            INTO l_existing_count
            FROM harvest_seasons
            WHERE season_start_date = l_temporary_start;
            EXIT WHEN l_existing_count = 0;
            l_temporary_start := l_temporary_start + 1;
            IF l_temporary_start >= DATE '0100-01-01' THEN
                agrifin_exceptions_pkg.raise_error(
                    -20009,
                    'Could not reserve a temporary season date for renaming.'
                );
            END IF;
        END LOOP;

        UPDATE harvest_seasons
        SET season_start_date = l_temporary_start,
            season_end_date = l_temporary_start + 1
        WHERE season_code = TRIM(p_old_season_code);

        INSERT INTO harvest_seasons (
            season_code, season_start_date, season_end_date
        )
        VALUES (
            TRIM(p_new_season_code), l_start_date, l_end_date
        );

        UPDATE harvests
        SET season_code = TRIM(p_new_season_code)
        WHERE season_code = TRIM(p_old_season_code);

        DELETE FROM harvest_seasons
        WHERE season_code = TRIM(p_old_season_code);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'The requested harvest season was not found.'
            );
    END rename_harvest_season;

    PROCEDURE set_commodity_price_policy(
        p_commodity_id      IN NUMBER,
        p_minimum_price_rwf IN NUMBER,
        p_agreed_price_rwf  IN NUMBER,
        p_maximum_price_rwf IN NUMBER
    ) IS
        l_commodity_count PLS_INTEGER;
        l_username app_users.username%TYPE;
    BEGIN
        require_admin;
        IF p_commodity_id IS NULL
           OR p_minimum_price_rwf IS NULL
           OR p_agreed_price_rwf IS NULL
           OR p_maximum_price_rwf IS NULL
           OR p_minimum_price_rwf <= 0
           OR p_minimum_price_rwf > p_agreed_price_rwf
           OR p_agreed_price_rwf > p_maximum_price_rwf
        THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Prices must be positive and ordered minimum, agreed, maximum.'
            );
        END IF;

        SELECT COUNT(*)
        INTO l_commodity_count
        FROM commodities
        WHERE commodity_id = p_commodity_id
          AND unit_type = 'WEIGHT'
          AND is_non_comparable = 'N'
          AND UPPER(unit) = 'KG';
        IF l_commodity_count = 0 THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Price guidance is limited to comparable per-kilogram commodities.'
            );
        END IF;

        l_username := current_username;
        MERGE INTO commodity_price_policies target
        USING (
            SELECT p_commodity_id AS commodity_id FROM dual
        ) source
        ON (target.commodity_id = source.commodity_id)
        WHEN MATCHED THEN UPDATE SET
            target.minimum_price_rwf = p_minimum_price_rwf,
            target.agreed_price_rwf = p_agreed_price_rwf,
            target.maximum_price_rwf = p_maximum_price_rwf,
            target.updated_by = l_username,
            target.updated_at = SYSTIMESTAMP
        WHEN NOT MATCHED THEN INSERT (
            commodity_id, minimum_price_rwf, agreed_price_rwf,
            maximum_price_rwf, updated_by, updated_at
        ) VALUES (
            p_commodity_id, p_minimum_price_rwf, p_agreed_price_rwf,
            p_maximum_price_rwf, l_username, SYSTIMESTAMP
        );
    END set_commodity_price_policy;

    PROCEDURE get_credit_risk_policy(
        p_base_interest_rate_pct OUT NUMBER,
        p_late_payment_premium_pct OUT NUMBER,
        p_default_premium_pct OUT NUMBER,
        p_maximum_interest_rate_pct OUT NUMBER,
        p_grace_period_days OUT NUMBER
    ) IS
    BEGIN
        require_admin;
        SELECT base_interest_rate_pct,
               late_payment_premium_pct,
               default_premium_pct,
               maximum_interest_rate_pct,
               grace_period_days
        INTO p_base_interest_rate_pct,
             p_late_payment_premium_pct,
             p_default_premium_pct,
             p_maximum_interest_rate_pct,
             p_grace_period_days
        FROM credit_risk_policy
        WHERE policy_id = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Credit-risk policy is not configured.'
            );
    END get_credit_risk_policy;

    PROCEDURE set_credit_risk_policy(
        p_base_interest_rate_pct IN NUMBER,
        p_late_payment_premium_pct IN NUMBER,
        p_default_premium_pct IN NUMBER,
        p_maximum_interest_rate_pct IN NUMBER,
        p_grace_period_days IN NUMBER
    ) IS
        l_username app_users.username%TYPE;
    BEGIN
        require_admin;
        IF p_base_interest_rate_pct IS NULL
           OR p_late_payment_premium_pct IS NULL
           OR p_default_premium_pct IS NULL
           OR p_maximum_interest_rate_pct IS NULL
           OR p_grace_period_days IS NULL
           OR p_base_interest_rate_pct < 0
           OR p_late_payment_premium_pct < 0
           OR p_default_premium_pct < 0
           OR p_maximum_interest_rate_pct < 0
           OR p_base_interest_rate_pct > p_maximum_interest_rate_pct
           OR p_maximum_interest_rate_pct > 15
           OR p_late_payment_premium_pct > 15
           OR p_default_premium_pct > 15
           OR p_grace_period_days NOT BETWEEN 0 AND 180
        THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Rates must be non-negative, base must not exceed the 15 percent cap, and grace days must be between 0 and 180.'
            );
        END IF;

        l_username := current_username;
        UPDATE credit_risk_policy
        SET base_interest_rate_pct = p_base_interest_rate_pct,
            late_payment_premium_pct = p_late_payment_premium_pct,
            default_premium_pct = p_default_premium_pct,
            maximum_interest_rate_pct = p_maximum_interest_rate_pct,
            grace_period_days = p_grace_period_days,
            updated_by = l_username,
            updated_at = SYSTIMESTAMP
        WHERE policy_id = 1;

        IF SQL%ROWCOUNT = 0 THEN
            agrifin_exceptions_pkg.raise_error(
                -20009,
                'Credit-risk policy is not configured.'
            );
        END IF;
    END set_credit_risk_policy;
END agrifin_admin_pkg;
/
