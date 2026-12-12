-- ============================================================================
-- COURSE: INSY 8311 - Database Development with PL/SQL
-- PROJECT: Rwandan Agricultural Market Prices and Food Security Intelligence System
-- SCRIPT: 03_security_and_rules_pkg.sql (Access Control & Business Rules)
-- ============================================================================

SET SERVEROUTPUT ON;

-- ============================================================================
-- 1. SECURITY & ACCESS CONTROL PACKAGE
-- ============================================================================
CREATE OR REPLACE PACKAGE pkg_security AS
    -- Session context variable so audit triggers record the real application user
    g_current_user_id NUMBER;

    -- Custom Exceptions
    e_user_not_found     EXCEPTION;
    e_account_inactive   EXCEPTION;
    e_unauthorized_role  EXCEPTION;
    e_inactivity_expired EXCEPTION;

    PRAGMA EXCEPTION_INIT(e_user_not_found,     -20000);
    PRAGMA EXCEPTION_INIT(e_account_inactive,   -20001);
    PRAGMA EXCEPTION_INIT(e_unauthorized_role,  -20002);
    PRAGMA EXCEPTION_INIT(e_inactivity_expired, -20003);

    -- Helper function to read dynamic threshold values (makes live demo rule changes instant)
    FUNCTION get_threshold(p_param_code IN VARCHAR2) RETURN NUMBER;

    -- Core authorization guard called at the start of every system action
    PROCEDURE check_access(p_user_id IN NUMBER, p_action_code IN VARCHAR2);

    -- Rule 6: Scan and disable accounts inactive > configured days (default 180)
    PROCEDURE enforce_inactivity_lock(p_admin_id IN NUMBER);
END pkg_security;
/

CREATE OR REPLACE PACKAGE BODY pkg_security AS

    FUNCTION get_threshold(p_param_code IN VARCHAR2) RETURN NUMBER IS
        v_val NUMBER;
    BEGIN
        SELECT param_value INTO v_val
        FROM system_thresholds
        WHERE param_code = UPPER(TRIM(p_param_code));

        RETURN v_val;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20099, 'Configuration Error: Threshold ' || p_param_code || ' not found.');
    END get_threshold;

    PROCEDURE check_access(p_user_id IN NUMBER, p_action_code IN VARCHAR2) IS
        v_status        users.status%TYPE;
        v_last_login    users.last_login_date%TYPE;
        v_role_id       users.role_id%TYPE;
        v_role_name     roles.role_name%TYPE;
        v_max_idle_days NUMBER;
        v_perm_count    NUMBER;
    BEGIN
        -- 1. Verify User Exists
        BEGIN
            SELECT u.status, u.last_login_date, u.role_id, r.role_name
            INTO v_status, v_last_login, v_role_id, v_role_name
            FROM users u
            JOIN roles r ON u.role_id = r.role_id
            WHERE u.user_id = p_user_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20000, 'Access Denied: User ID ' || p_user_id || ' does not exist.');
        END;

        -- 2. Block Already Inactive Accounts
        IF v_status = 'INACTIVE' THEN
            RAISE_APPLICATION_ERROR(-20001, 'Access Denied: User account (ID ' || p_user_id || ') is INACTIVE.');
        END IF;

        -- 3. Rule 6: Auto-lock if inactive > configured days (default 180)
        v_max_idle_days := get_threshold('INACTIVITY_LOCK_DAYS');
        IF (SYSDATE - v_last_login) > v_max_idle_days THEN
            UPDATE users
            SET status = 'INACTIVE'
            WHERE user_id = p_user_id;
            COMMIT;

            RAISE_APPLICATION_ERROR(
                -20003,
                'Rule 6 Violated (Account Inactivity Lock): Account inactive for '
                || TRUNC(SYSDATE - v_last_login) || ' days (limit: ' || v_max_idle_days || ' days). Account now disabled.'
            );
        END IF;

        -- 4. Verify Role Permission for Requested Action
        SELECT COUNT(*) INTO v_perm_count
        FROM role_permissions
        WHERE role_id = v_role_id
          AND action_code = UPPER(TRIM(p_action_code));

        IF v_perm_count = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20002,
                'Access Denied: Role [' || v_role_name || '] is not authorized to perform [' || p_action_code || '].'
            );
        END IF;

        -- 5. Set Session User Context & Refresh Activity Timestamp
        g_current_user_id := p_user_id;
        UPDATE users SET last_login_date = SYSDATE WHERE user_id = p_user_id;
    END check_access;

    PROCEDURE enforce_inactivity_lock(p_admin_id IN NUMBER) IS
        v_limit_days NUMBER;
        v_locked_cnt NUMBER := 0;
        CURSOR c_idle_users(cp_days NUMBER) IS
            SELECT user_id, full_name, last_login_date
            FROM users
            WHERE status = 'ACTIVE'
              AND (SYSDATE - last_login_date) > cp_days
            FOR UPDATE;
    BEGIN
        check_access(p_admin_id, 'MANAGE_USERS');
        v_limit_days := get_threshold('INACTIVITY_LOCK_DAYS');

        FOR rec IN c_idle_users(v_limit_days) LOOP
            UPDATE users
            SET status = 'INACTIVE'
            WHERE CURRENT OF c_idle_users;

            v_locked_cnt := v_locked_cnt + 1;
            DBMS_OUTPUT.PUT_LINE('Locked inactive user: ' || rec.full_name || ' (ID: ' || rec.user_id || ')');
        END LOOP;

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Total accounts locked for >' || v_limit_days || ' days inactivity: ' || v_locked_cnt);
    END enforce_inactivity_lock;

END pkg_security;
/

-- ============================================================================
-- 2. CORE BUSINESS OPERATIONS & RULES PACKAGE
-- ============================================================================
CREATE OR REPLACE PACKAGE pkg_market_ops AS
    -- Custom Business Rule Exceptions
    e_invalid_quantity   EXCEPTION;
    e_price_outlier      EXCEPTION;
    e_duplicate_daily    EXCEPTION;

    PRAGMA EXCEPTION_INIT(e_invalid_quantity, -20010);
    PRAGMA EXCEPTION_INIT(e_price_outlier,    -20011);
    PRAGMA EXCEPTION_INIT(e_duplicate_daily,  -20012);

    -- Action 1: Record a new daily market price (Enforces Rules 2 & 4)
    PROCEDURE record_daily_price(
        p_user_id      IN NUMBER,
        p_market_id    IN NUMBER,
        p_commodity_id IN NUMBER,
        p_price_date   IN DATE,
        p_unit_price   IN NUMBER,
        p_price_type   IN VARCHAR2 DEFAULT 'RETAIL'
    );

    -- Action 2: Register a commercial bulk transaction (Enforces Rule 1)
    PROCEDURE register_bulk_transaction(
        p_user_id      IN NUMBER,
        p_market_id    IN NUMBER,
        p_commodity_id IN NUMBER,
        p_quantity_kg  IN NUMBER,
        p_agreed_price IN NUMBER
    );

    -- Action 3: Update system threshold or subsidy parameter (Enforces Rule 3)
    PROCEDURE update_system_threshold(
        p_user_id    IN NUMBER,
        p_param_code IN VARCHAR2,
        p_new_value  IN NUMBER
    );
END pkg_market_ops;
/

CREATE OR REPLACE PACKAGE BODY pkg_market_ops AS

    PROCEDURE record_daily_price(
        p_user_id      IN NUMBER,
        p_market_id    IN NUMBER,
        p_commodity_id IN NUMBER,
        p_price_date   IN DATE,
        p_unit_price   IN NUMBER,
        p_price_type   IN VARCHAR2 DEFAULT 'RETAIL'
    ) IS
        v_min_price NUMBER;
        v_max_price NUMBER;
        v_comm_name commodities.commodity_name%TYPE;
        v_exists    NUMBER;
        v_clean_dt  DATE := TRUNC(NVL(p_price_date, SYSDATE));
        v_ptype     VARCHAR2(15) := UPPER(TRIM(NVL(p_price_type, 'RETAIL')));
    BEGIN
        -- Security Check (Active user with RECORD_PRICE permission)
        pkg_security.check_access(p_user_id, 'RECORD_PRICE');

        -- Rule 2: Outlier Verification against Commodity Bounds
        SELECT commodity_name, min_valid_price, max_valid_price
        INTO v_comm_name, v_min_price, v_max_price
        FROM commodities
        WHERE commodity_id = p_commodity_id;

        IF p_unit_price < v_min_price OR p_unit_price > v_max_price THEN
            RAISE_APPLICATION_ERROR(
                -20011,
                'Rule 2 Violated (Outlier Price): ' || p_unit_price || ' RWF for ' || v_comm_name
                || ' is outside valid historical bounds [' || v_min_price || ' - ' || v_max_price || ' RWF].'
            );
        END IF;

        -- Rule 4: Unique Daily Pricing Check
        SELECT COUNT(*) INTO v_exists
        FROM daily_market_prices
        WHERE market_id = p_market_id
          AND commodity_id = p_commodity_id
          AND price_date = v_clean_dt
          AND price_type = v_ptype;

        IF v_exists > 0 THEN
            RAISE_APPLICATION_ERROR(
                -20012,
                'Rule 4 Violated (Unique Daily Pricing): Market ID ' || p_market_id
                || ' already has an active ' || v_ptype || ' price for ' || v_comm_name
                || ' on ' || TO_CHAR(v_clean_dt, 'YYYY-MM-DD') || '.'
            );
        END IF;

        -- Insert Valid Daily Price (Triggers in Step 4 will check for 30% spikes & audit)
        INSERT INTO daily_market_prices (
            market_id, commodity_id, price_date, unit_price_rwf, price_type, recorded_by
        ) VALUES (
            p_market_id, p_commodity_id, v_clean_dt, p_unit_price, v_ptype, p_user_id
        );

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('SUCCESS: Recorded ' || p_unit_price || ' RWF/KG for ' || v_comm_name || ' on ' || TO_CHAR(v_clean_dt, 'YYYY-MM-DD'));
    END record_daily_price;

    PROCEDURE register_bulk_transaction(
        p_user_id      IN NUMBER,
        p_market_id    IN NUMBER,
        p_commodity_id IN NUMBER,
        p_quantity_kg  IN NUMBER,
        p_agreed_price IN NUMBER
    ) IS
        v_total_val NUMBER(15,2);
    BEGIN
        -- Security Check (Active user with LOG_TRANSACTION permission)
        pkg_security.check_access(p_user_id, 'LOG_TRANSACTION');

        -- Rule 1: Valid Transaction Quantities (> 0)
        IF p_quantity_kg IS NULL OR p_quantity_kg <= 0 THEN
            RAISE_APPLICATION_ERROR(
                -20010,
                'Rule 1 Violated (Invalid Quantity): Transaction quantity (' || NVL(TO_CHAR(p_quantity_kg), 'NULL')
                || ' KG) must be strictly greater than 0.'
            );
        END IF;

        IF p_agreed_price IS NULL OR p_agreed_price <= 0 THEN
            RAISE_APPLICATION_ERROR(-20010, 'Invalid Price: Agreed unit price must be greater than 0 RWF.');
        END IF;

        v_total_val := ROUND(p_quantity_kg * p_agreed_price, 2);

        INSERT INTO bulk_transactions (
            trader_id, market_id, commodity_id, transaction_date,
            quantity_kg, agreed_price_rwf, total_value_rwf, shipment_status
        ) VALUES (
            p_user_id, p_market_id, p_commodity_id, TRUNC(SYSDATE),
            p_quantity_kg, p_agreed_price, v_total_val, 'COMPLETED'
        );

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('SUCCESS: Bulk transaction logged (' || p_quantity_kg || ' KG @ ' || p_agreed_price || ' RWF = ' || v_total_val || ' RWF).');
    END register_bulk_transaction;

    PROCEDURE update_system_threshold(
        p_user_id    IN NUMBER,
        p_param_code IN VARCHAR2,
        p_new_value  IN NUMBER
    ) IS
    BEGIN
        -- Rule 3: Admin Privilege Restriction (Only active ADMIN role has MANAGE_THRESHOLDS)
        pkg_security.check_access(p_user_id, 'MANAGE_THRESHOLDS');

        UPDATE system_thresholds
        SET param_value = p_new_value,
            updated_by  = p_user_id,
            updated_at  = SYSTIMESTAMP
        WHERE param_code = UPPER(TRIM(p_param_code));

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20099, 'Parameter ' || p_param_code || ' does not exist in SYSTEM_THRESHOLDS.');
        END IF;

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('SUCCESS: Threshold [' || UPPER(p_param_code) || '] updated to ' || p_new_value || ' by Admin ID ' || p_user_id);
    END update_system_threshold;

END pkg_market_ops;
/