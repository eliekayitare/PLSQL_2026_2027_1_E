-- 06_login_dashboard.sql
-- Login, role-based dashboard, and menu wiring

-- 1. Demo passwords (stored as SHA-256 hashes)
UPDATE users SET password_hash = RAWTOHEX(STANDARD_HASH('Admin@123',    'SHA256')) WHERE username = 'admin_linda';
UPDATE users SET password_hash = RAWTOHEX(STANDARD_HASH('Analyst@123',  'SHA256')) WHERE username = 'analyst_bob';
UPDATE users SET password_hash = RAWTOHEX(STANDARD_HASH('Trader@123',   'SHA256')) WHERE username = 'trader_john';
UPDATE users SET password_hash = RAWTOHEX(STANDARD_HASH('Inactive@123', 'SHA256')) WHERE username = 'inactive_test_user';
COMMIT;

-- 2. Login
CREATE OR REPLACE PROCEDURE tariff_login(
    p_username IN  VARCHAR2,
    p_password IN  VARCHAR2,
    p_user_id  OUT NUMBER,
    p_role     OUT VARCHAR2,
    p_message  OUT VARCHAR2
) AS
    v_hash       users.password_hash%TYPE;
    v_active     users.is_active%TYPE;
    v_input_hash VARCHAR2(64);
BEGIN
    SELECT user_id, role, password_hash, is_active
      INTO p_user_id, p_role, v_hash, v_active
      FROM users
     WHERE username = p_username;

    SELECT RAWTOHEX(STANDARD_HASH(p_password, 'SHA256'))
      INTO v_input_hash
      FROM dual;

    IF v_active <> 'Y' THEN
        p_user_id := NULL;
        p_role    := NULL;
        p_message := 'Account is inactive. Contact an administrator.';
    ELSIF v_hash = v_input_hash THEN
        p_message := 'Login successful. Welcome, ' || p_username || ' (' || p_role || ').';
    ELSE
        p_user_id := NULL;
        p_role    := NULL;
        p_message := 'Invalid username or password.';
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_user_id := NULL;
        p_role    := NULL;
        p_message := 'Invalid username or password.';
END;
/

-- 3. Dashboard
CREATE OR REPLACE PROCEDURE tariff_dashboard(
    p_user_id IN NUMBER,
    p_role    IN VARCHAR2
) AS
    v_name     users.username%TYPE;
    v_products NUMBER;
    v_partners NUMBER;
    v_tariffs  NUMBER;
    v_avg      NUMBER;
    v_latest   NUMBER;
BEGIN
    BEGIN
        SELECT username INTO v_name FROM users WHERE user_id = p_user_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN v_name := 'unknown';
    END;

    SELECT COUNT(*) INTO v_products FROM products;
    SELECT COUNT(*) INTO v_partners FROM partners;
    SELECT COUNT(*), ROUND(AVG(applied_rate), 2), MAX(year)
      INTO v_tariffs, v_avg, v_latest
      FROM tariffs;

    DBMS_OUTPUT.PUT_LINE('==========================================');
    DBMS_OUTPUT.PUT_LINE(' DASHBOARD - ' || v_name || ' (' || p_role || ')');
    DBMS_OUTPUT.PUT_LINE('==========================================');
    DBMS_OUTPUT.PUT_LINE('Products tracked : ' || v_products);
    DBMS_OUTPUT.PUT_LINE('Trading partners : ' || v_partners);
    DBMS_OUTPUT.PUT_LINE('Tariff records   : ' || v_tariffs);
    DBMS_OUTPUT.PUT_LINE('Average applied rate: ' || v_avg || '%');
    DBMS_OUTPUT.PUT_LINE('Latest year in data : ' || v_latest);

    IF UPPER(p_role) = 'TRADER' THEN
        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('--- Latest 5 alerts ---');
        FOR r IN (
            SELECT a.alert_date, a.alert_message, p.product_name
              FROM alerts a
              LEFT JOIN tariffs t  ON t.tariff_id    = a.tariff_id
              LEFT JOIN products p ON p.product_code = t.product_code
             ORDER BY a.alert_date DESC
             FETCH FIRST 5 ROWS ONLY
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(TO_CHAR(r.alert_date, 'YYYY-MM-DD') || ' | '
                || SUBSTR(r.product_name, 1, 40) || ' | ' || r.alert_message);
        END LOOP;

    ELSIF UPPER(p_role) IN ('ADMIN', 'ANALYST') THEN
        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('--- Top 5 highest applied tariffs ---');
        FOR r IN (
            SELECT p.product_name, pt.partner_name, t.year, t.applied_rate
              FROM tariffs t
              JOIN products p  ON p.product_code  = t.product_code
              LEFT JOIN partners pt ON pt.partner_code = t.partner_code
             ORDER BY t.applied_rate DESC NULLS LAST
             FETCH FIRST 5 ROWS ONLY
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(r.applied_rate || '% | ' || SUBSTR(r.product_name, 1, 40)
                || ' | ' || r.partner_name || ' | ' || r.year);
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('--- Latest 5 predictions ---');
        FOR r IN (
            SELECT p.product_name, pr.prediction_year,
                   pr.moving_avg_rate, pr.linear_trend_rate
              FROM predictions pr
              LEFT JOIN products p ON p.product_code = pr.product_code
             ORDER BY pr.prediction_id DESC
             FETCH FIRST 5 ROWS ONLY
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(SUBSTR(r.product_name, 1, 40) || ' | ' || r.prediction_year
                || ' | Moving Avg: ' || r.moving_avg_rate
                || '% | Linear Trend: ' || r.linear_trend_rate || '%');
        END LOOP;
    END IF;
END;
/

-- 4. Menu wiring: login, then dashboard, then the chosen menu action
CREATE OR REPLACE PROCEDURE tariff_run(
    p_username IN VARCHAR2,
    p_password IN VARCHAR2,
    p_choice   IN NUMBER
) AS
    v_id   NUMBER;
    v_role VARCHAR2(50);
    v_msg  VARCHAR2(500);
BEGIN
    tariff_login(p_username, p_password, v_id, v_role, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    IF v_id IS NOT NULL THEN
        tariff_dashboard(v_id, v_role);
        DBMS_OUTPUT.PUT_LINE('');
        tariff_interface_pkg.execute_action(p_user_id => v_id, p_choice => p_choice);
    END IF;
END;
/