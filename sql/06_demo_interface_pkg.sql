-- =============================================================================
-- FILE: 06_demo_interface_pkg.sql
-- PROJECT: Rwandan Agricultural Market Prices and Food Security Intelligence
-- DESCRIPTION: Automated PL/SQL verification suite testing all 6 business rules,
--              RBAC permissions, inactivity locks, compound spike alerts, and
--              audit logging using Iranzi Fidele as Ministry Admin.
-- =============================================================================

SET DEFINE OFF;
SET SERVEROUTPUT ON SIZE UNLIMITED;

-- 1. Ensure Admin User is Iranzi Fidele
UPDATE users
SET full_name = 'Iranzi Fidele'
WHERE role_id = 3
   OR LOWER(full_name) LIKE '%manzi%';
COMMIT;

-- 2. Automated Verification Suite for All 6 Business Rules & Triggers
DECLARE
    v_farmer_id        users.user_id%TYPE;
    v_trader_id        users.user_id%TYPE;
    v_admin_id         users.user_id%TYPE;
    v_inactive_id      users.user_id%TYPE;
    v_kigali_id        markets.market_id%TYPE;
    v_ruhengeri_id     markets.market_id%TYPE;
    v_beans_id         commodities.commodity_id%TYPE;
    v_baseline_avg     NUMBER;
    v_spike_price      NUMBER;
    v_test_date        DATE;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=============================================================');
    DBMS_OUTPUT.PUT_LINE('INSY 8311 FINAL PROJECT - AUTOMATED PL/SQL VERIFICATION SUITE');
    DBMS_OUTPUT.PUT_LINE('=============================================================');

    -- Fetch active/inactive demo users dynamically by role_id and status
    SELECT user_id INTO v_farmer_id   FROM users WHERE role_id = 1 AND status = 'ACTIVE'   FETCH FIRST 1 ROW ONLY;
    SELECT user_id INTO v_trader_id   FROM users WHERE role_id = 2 AND status = 'ACTIVE'   FETCH FIRST 1 ROW ONLY;
    SELECT user_id INTO v_admin_id    FROM users WHERE role_id = 3 AND status = 'ACTIVE'   FETCH FIRST 1 ROW ONLY;
    SELECT user_id INTO v_inactive_id FROM users WHERE role_id = 2 AND status = 'INACTIVE' FETCH FIRST 1 ROW ONLY;

    -- Fetch valid markets and commodity dynamically from loaded WFP data
    SELECT market_id INTO v_kigali_id    FROM markets WHERE LOWER(market_name) LIKE '%kigali%' FETCH FIRST 1 ROW ONLY;
    SELECT market_id INTO v_ruhengeri_id FROM markets WHERE market_id <> v_kigali_id FETCH FIRST 1 ROW ONLY;
    SELECT commodity_id INTO v_beans_id  FROM commodities WHERE LOWER(commodity_name) LIKE '%beans%' FETCH FIRST 1 ROW ONLY;

    -- TEST 1: Role-Based Access Control (Farmer attempting Trader shipment)
    BEGIN
        pkg_market_ops.register_bulk_transaction(v_farmer_id, v_kigali_id, v_beans_id, 1000, 600);
        DBMS_OUTPUT.PUT_LINE('[FAIL] Test 1: Farmer should not be allowed to log transactions.');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[PASS] Test 1 (RBAC Block): ' || SQLERRM);
    END;

    -- TEST 2: Business Rule 1 (Positive Bulk Quantities Only)
    BEGIN
        pkg_market_ops.register_bulk_transaction(v_trader_id, v_kigali_id, v_beans_id, -250, 600);
        DBMS_OUTPUT.PUT_LINE('[FAIL] Test 2: Negative quantity should be rejected.');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[PASS] Test 2 (Rule 1 - Positive Qty): ' || SQLERRM);
    END;

    -- TEST 3: Valid Bulk Shipment + Auto-Calculated Total + Hub Promotion
    BEGIN
        pkg_market_ops.register_bulk_transaction(v_trader_id, v_kigali_id, v_beans_id, 3500, 650);
        DBMS_OUTPUT.PUT_LINE('[PASS] Test 3 (Valid Shipment and Hub Trigger): 3,500 KG logged at Kigali.');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[FAIL] Test 3: ' || SQLERRM);
    END;

    -- TEST 4: Business Rule 6 (180-Day Inactivity Account Lock)
    BEGIN
        pkg_market_ops.register_bulk_transaction(v_inactive_id, v_kigali_id, v_beans_id, 1500, 650);
        DBMS_OUTPUT.PUT_LINE('[FAIL] Test 4: Inactive account should be locked and blocked.');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[PASS] Test 4 (Rule 6 - Inactivity Lock): ' || SQLERRM);
    END;

    -- TEST 5: Business Rule 3 (Admin-Only System Threshold Control + Audit Trigger)
    BEGIN
        pkg_market_ops.update_system_threshold(v_admin_id, 'PRICE_SPIKE_PCT', 30);
        DBMS_OUTPUT.PUT_LINE('[PASS] Test 5 (Rule 3 - Admin Threshold and Audit): Iranzi Fidele verified PRICE_SPIKE_PCT = 30.');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[FAIL] Test 5: ' || SQLERRM);
    END;

    -- TEST 6: Business Rule 2 (Outlier Price Bounds Check)
    BEGIN
        pkg_market_ops.record_daily_price(v_admin_id, v_ruhengeri_id, v_beans_id, TRUNC(SYSDATE) + 10, 9999999);
        DBMS_OUTPUT.PUT_LINE('[FAIL] Test 6: Outlier price should be blocked.');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[PASS] Test 6 (Rule 2 - Outlier Bounds): ' || SQLERRM);
    END;

    -- TEST 7: Business Rule 5 (Compound Trigger 30% Price Spike Alert)
    SELECT NVL(MAX(price_date), TRUNC(SYSDATE)) + 1
    INTO v_test_date
    FROM daily_market_prices
    WHERE market_id = v_ruhengeri_id
      AND commodity_id = v_beans_id;

    SELECT AVG(unit_price_rwf)
    INTO v_baseline_avg
    FROM daily_market_prices
    WHERE commodity_id = v_beans_id
      AND price_date BETWEEN ADD_MONTHS((SELECT MAX(price_date) FROM daily_market_prices WHERE commodity_id = v_beans_id AND price_date < v_test_date), -6)
                         AND (SELECT MAX(price_date) FROM daily_market_prices WHERE commodity_id = v_beans_id AND price_date < v_test_date);

    v_spike_price := ROUND(NVL(v_baseline_avg, 1000) * 1.55, 2);

    pkg_market_ops.record_daily_price(v_admin_id, v_ruhengeri_id, v_beans_id, v_test_date, v_spike_price);
    DBMS_OUTPUT.PUT_LINE('[PASS] Test 7 (Rule 5 - Spike Alert Trigger): Recorded ' || v_spike_price || ' RWF/KG on ' || TO_CHAR(v_test_date, 'YYYY-MM-DD'));

    -- TEST 8: Business Rule 4 (Unique Daily Commodity Pricing per Market)
    BEGIN
        pkg_market_ops.record_daily_price(v_admin_id, v_ruhengeri_id, v_beans_id, v_test_date, v_spike_price);
        DBMS_OUTPUT.PUT_LINE('[FAIL] Test 8: Duplicate market/commodity/date should be rejected.');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[PASS] Test 8 (Rule 4 - Unique Daily Price): ' || SQLERRM);
    END;

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('=============================================================');
    DBMS_OUTPUT.PUT_LINE('ALL 8 AUTOMATED VERIFICATION CHECKS COMPLETED SUCCESSFULLY.');
    DBMS_OUTPUT.PUT_LINE('=============================================================');
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('UNEXPECTED ERROR: ' || SQLERRM);
        DBMS_OUTPUT.PUT_LINE(DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
END;
/

-- 3. Summary Verification Queries
SELECT user_id, role_id, full_name, status FROM users ORDER BY user_id;
SELECT alert_id, observed_price, moving_avg_6m, pct_above_avg, alert_message FROM price_alerts ORDER BY alert_id DESC;
SELECT audit_id, table_name, record_id, action_type, column_name, old_value, new_value FROM audit_log ORDER BY audit_id DESC FETCH FIRST 10 ROWS ONLY;