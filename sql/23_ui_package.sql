CREATE OR REPLACE PACKAGE pkg_medtrack_ui AS
    PROCEDURE dashboard         (p_username IN VARCHAR2);
    PROCEDURE stock_alerts      (p_username IN VARCHAR2, p_pharmacy IN VARCHAR2 DEFAULT NULL);
    PROCEDURE find_medicine     (p_username IN VARCHAR2, p_name IN VARCHAR2);
    PROCEDURE shortage_outlook  (p_username IN VARCHAR2);
    PROCEDURE shortage_warnings (p_username IN VARCHAR2, p_pharmacy IN VARCHAR2 DEFAULT NULL);
END pkg_medtrack_ui;
/

CREATE OR REPLACE PACKAGE BODY pkg_medtrack_ui AS

    PROCEDURE deny (p_user IN VARCHAR2, p_code IN NUMBER, p_msg IN VARCHAR2) IS
    BEGIN
        log_blocked_action(p_user, 'APP_USERS', p_user, p_msg);
        RAISE_APPLICATION_ERROR(p_code, p_msg);
    END deny;

    -- Checks that the user exists, is active and has an allowed role. Returns the role.
    FUNCTION require_role (p_user IN VARCHAR2, p_allowed IN VARCHAR2) RETURN VARCHAR2 IS
        v_status app_users.status%TYPE;
        v_role   roles.role_name%TYPE;
    BEGIN
        BEGIN
            SELECT u.status, r.role_name INTO v_status, v_role
              FROM app_users u JOIN roles r ON r.role_id = u.role_id
             WHERE u.username = p_user;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                deny(p_user, -20101, 'User ' || p_user || ' does not exist.');
        END;
        IF v_status <> 'ACTIVE' THEN
            deny(p_user, -20102, 'Account ' || p_user || ' is inactive. No action is allowed.');
        END IF;
        IF INSTR(',' || p_allowed || ',', ',' || v_role || ',') = 0 THEN
            deny(p_user, -20103, 'Role ' || v_role || ' cannot view this. Allowed: '
                                 || REPLACE(p_allowed, ',', ', ') || '.');
        END IF;
        RETURN v_role;
    END require_role;

    FUNCTION own_pharmacy (p_user IN VARCHAR2) RETURN VARCHAR2 IS
        v_name pharmacies.pharmacy_name%TYPE;
    BEGIN
        SELECT p.pharmacy_name INTO v_name
          FROM app_users u JOIN pharmacies p ON p.pharmacy_id = u.pharmacy_id
         WHERE u.username = p_user;
        RETURN v_name;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN '(none)';
    END own_pharmacy;

    PROCEDURE line (p_label IN VARCHAR2, p_value IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(RPAD(p_label, 34) || p_value);
    END line;

    PROCEDURE dashboard (p_username IN VARCHAR2) IS
        v_role VARCHAR2(30);
    BEGIN
        v_role := require_role(p_username, 'ADMIN,HEALTH_OFFICER');
        DBMS_OUTPUT.PUT_LINE('=== MEDTRACK DASHBOARD ===');
        FOR r IN (SELECT * FROM v_dashboard) LOOP
            line('Registered medicines',           r.total_medicines);
            line('  Over the counter',             r.otc_medicines);
            line('  Prescription',                 r.prescription_medicines);
            line('  Special authorization',        r.special_auth_medicines);
            line('  Prohibited',                   r.prohibited_medicines);
            line('Stock rows available',           r.stock_rows_available);
            line('Stock rows low',                 r.stock_rows_low);
            line('Stock rows out of stock',        r.stock_rows_out);
            line('Batches expired',                r.batches_expired);
            line('Batches expiring in 90 days',    r.batches_expiring_90d);
            line('Pending reorders',               r.pending_reorders);
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('(Stock figures are simulated sample data.)');
    END dashboard;

    PROCEDURE stock_alerts (p_username IN VARCHAR2, p_pharmacy IN VARCHAR2 DEFAULT NULL) IS
        v_role  VARCHAR2(30);
        v_pharm pharmacies.pharmacy_name%TYPE;
        v_n     PLS_INTEGER := 0;
    BEGIN
        v_role := require_role(p_username, 'ADMIN,HEALTH_OFFICER,PHARMACY_STAFF');
        IF v_role = 'PHARMACY_STAFF' THEN
            v_pharm := own_pharmacy(p_username);   -- staff only see their own pharmacy
        ELSE
            v_pharm := p_pharmacy;
        END IF;

        DBMS_OUTPUT.PUT_LINE('=== STOCK ALERTS (worst first, max 20) ===');
        FOR r IN (SELECT pharmacy_name, brand_name, alert_type, quantity_on_hand, min_level,
                         TO_CHAR(expiry_date, 'YYYY-MM-DD') AS exp
                    FROM v_stock_alerts
                   WHERE v_pharm IS NULL OR pharmacy_name = v_pharm
                   ORDER BY CASE alert_type WHEN 'EXPIRED' THEN 1 WHEN 'OUT OF STOCK' THEN 2
                                            WHEN 'EXPIRING WITHIN 90 DAYS' THEN 3 ELSE 4 END,
                            expiry_date
                   FETCH FIRST 20 ROWS ONLY) LOOP
            v_n := v_n + 1;
            DBMS_OUTPUT.PUT_LINE(RPAD(r.alert_type, 25) || RPAD(SUBSTR(r.brand_name, 1, 32), 34)
                                 || 'qty ' || LPAD(r.quantity_on_hand, 4) || ' (min ' || r.min_level
                                 || ')  exp ' || r.exp || '  ' || r.pharmacy_name);
        END LOOP;
        IF v_n = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No alerts.');
        END IF;
    END stock_alerts;

    PROCEDURE find_medicine (p_username IN VARCHAR2, p_name IN VARCHAR2) IS
        v_role VARCHAR2(30);
        v_n    PLS_INTEGER := 0;
    BEGIN
        v_role := require_role(p_username, 'ADMIN,HEALTH_OFFICER,PHARMACY_STAFF,PATIENT');
        IF p_name IS NULL OR LENGTH(TRIM(p_name)) < 3 THEN
            RAISE_APPLICATION_ERROR(-20112, 'Type at least 3 letters of the medicine name.');
        END IF;

        DBMS_OUTPUT.PUT_LINE('=== AVAILABILITY FOR "' || TRIM(p_name) || '" (max 15) ===');
        FOR r IN (SELECT brand_name, pharmacy_name, district, availability, needs_prescription, dispensing_type
                    FROM v_public_availability
                   WHERE UPPER(brand_name) LIKE '%' || UPPER(TRIM(p_name)) || '%'
                   ORDER BY brand_name, pharmacy_name
                   FETCH FIRST 15 ROWS ONLY) LOOP
            v_n := v_n + 1;
            DBMS_OUTPUT.PUT_LINE(RPAD(SUBSTR(r.brand_name, 1, 30), 32) || RPAD(r.availability, 14)
                                 || 'Prescription needed: ' || RPAD(r.needs_prescription, 4)
                                 || RPAD('(' || r.dispensing_type || ')', 16)
                                 || r.pharmacy_name || ', ' || r.district);
        END LOOP;
        IF v_n = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No recorded availability found.');
        END IF;
        DBMS_OUTPUT.PUT_LINE('(Pharmacies and availability are simulated sample data.)');
    END find_medicine;

    PROCEDURE shortage_outlook (p_username IN VARCHAR2) IS
        v_role VARCHAR2(30);
        v_n    PLS_INTEGER := 0;
    BEGIN
        v_role := require_role(p_username, 'ADMIN,HEALTH_OFFICER');
        DBMS_OUTPUT.PUT_LINE('=== SHORTAGE OUTLOOK (new drugs posted per month) ===');
        FOR r IN (SELECT * FROM v_shortage_outlook ORDER BY forecast_month) LOOP
            v_n := v_n + 1;
            DBMS_OUTPUT.PUT_LINE(r.forecast_month || '  method ' || RPAD(r.method, 11)
                                 || 'predicted ' || LPAD(r.predicted_postings, 5)
                                 || '  12-month average ' || r.avg_last_12_months
                                 || '  outlook ' || r.outlook);
        END LOOP;
        IF v_n = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No forecast yet. Run: EXEC refresh_forecast;');
        END IF;
    END shortage_outlook;

    PROCEDURE shortage_warnings (p_username IN VARCHAR2, p_pharmacy IN VARCHAR2 DEFAULT NULL) IS
        v_role  VARCHAR2(30);
        v_pharm pharmacies.pharmacy_name%TYPE;
        v_n     PLS_INTEGER := 0;
    BEGIN
        v_role := require_role(p_username, 'ADMIN,HEALTH_OFFICER,PHARMACY_STAFF');
        IF v_role = 'PHARMACY_STAFF' THEN
            v_pharm := own_pharmacy(p_username);
        ELSE
            v_pharm := p_pharmacy;
        END IF;

        DBMS_OUTPUT.PUT_LINE('=== STOCKED MEDICINES WITH A CURRENT FDA SHORTAGE (max 15) ===');
        FOR r IN (SELECT pharmacy_name, brand_name, quantity_on_hand, min_level, warning,
                         shortage_reason_category
                    FROM v_stock_shortage_warnings
                   WHERE v_pharm IS NULL OR pharmacy_name = v_pharm
                   ORDER BY CASE WHEN warning LIKE 'REORDER%' THEN 1 ELSE 2 END, quantity_on_hand
                   FETCH FIRST 15 ROWS ONLY) LOOP
            v_n := v_n + 1;
            DBMS_OUTPUT.PUT_LINE(RPAD(r.warning, 32) || RPAD(SUBSTR(r.brand_name, 1, 30), 32)
                                 || 'qty ' || LPAD(r.quantity_on_hand, 4)
                                 || '  reason: ' || NVL(r.shortage_reason_category, 'n/a')
                                 || '  ' || r.pharmacy_name);
        END LOOP;
        IF v_n = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No warnings.');
        END IF;
    END shortage_warnings;

END pkg_medtrack_ui;
/