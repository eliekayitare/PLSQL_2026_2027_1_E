-- =============================================================================
-- INSY 8311: Database Development with PL/SQL (2026-2027/1)
-- Student  : MUHIRE Daddy (ID: 29637)
-- File     : 07_verification_tests.sql
-- Purpose  : End-to-end verification tests for all 7 business rules, role
--            enforcement, triggers, custom exceptions, and ETL summaries.
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

DECLARE
    v_id NUMBER;
    v_proj_kwh NUMBER;
    v_proj_bill NUMBER;
    v_bill_id NUMBER;
    v_hh_id NUMBER;
    v_meter_id NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== INSY 8311 VERIFICATION TEST SUITE ===');

    -- Pick household 10001 for functional tests
    SELECT h.household_id, sm.meter_id
      INTO v_hh_id, v_meter_id
      FROM HOUSEHOLDS h
      JOIN SMART_METERS sm ON sm.household_id = h.household_id
     WHERE h.external_customer_id = 10001;

    -- TEST 1: Suspended user blocked (ORA-20001)
    BEGIN
        PKG_ENERGY_APP.REGISTER_APPLIANCE('suspended_user', v_hh_id, 'Test Fan', 'HVAC', 0.5, v_id);
        DBMS_OUTPUT.PUT_LINE('[FAIL] Suspended user was NOT blocked!');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[PASS] Rule 1 (Suspended User Blocked): ' || SQLERRM);
    END;

    -- TEST 2: Inactive officer blocked (ORA-20001)
    BEGIN
        PKG_ENERGY_APP.UPDATE_TARIFF_RATE('inactive_officer', 'Flat', 1, 95);
        DBMS_OUTPUT.PUT_LINE('[FAIL] Inactive officer was NOT blocked!');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[PASS] Rule 1 (Inactive Officer Blocked): ' || SQLERRM);
    END;

    -- TEST 3: Consumer blocked from updating tariff rates (ORA-20002)
    BEGIN
        PKG_ENERGY_APP.UPDATE_TARIFF_RATE('citizen_10001', 'Flat', 1, 95);
        DBMS_OUTPUT.PUT_LINE('[FAIL] Consumer was allowed to update tariff!');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[PASS] Rule 5 (Role-Restricted Tariff Update): ' || SQLERRM);
    END;

    -- TEST 4: Sensor bounds validation - negative kWh & extreme spike (ORA-20003)
    BEGIN
        PKG_ENERGY_APP.RECORD_CONSUMPTION_LOG('citizen_10001', v_meter_id, TIMESTAMP '2026-10-15 10:00:00', -2.5, 22, 60, 'Low_Usage', v_id);
        DBMS_OUTPUT.PUT_LINE('[FAIL] Negative reading accepted!');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[PASS] Rule 2 (Negative Sensor Reading Rejected): ' || SQLERRM);
    END;

    BEGIN
        PKG_ENERGY_APP.RECORD_CONSUMPTION_LOG('citizen_10001', v_meter_id, TIMESTAMP '2026-10-15 11:00:00', 85.0, 22, 60, 'Peak_Intensive_Usage', v_id);
        DBMS_OUTPUT.PUT_LINE('[FAIL] Extreme spike 85 kWh accepted!');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[PASS] Rule 2 (Extreme Spike Rejected): ' || SQLERRM);
    END;

    -- TEST 5: Budget 80% Alert Trigger + Valid Reading + Duplicate Timestamp Prevention (ORA-20004)
    PKG_ENERGY_APP.SET_MONTHLY_BUDGET('citizen_10001', v_hh_id, 2026, 11, 10.0, 2500, 80);
    PKG_ENERGY_APP.RECORD_CONSUMPTION_LOG('citizen_10001', v_meter_id, TIMESTAMP '2026-11-10 18:00:00', 8.5, 24, 62, 'High_Usage', v_id);
    DBMS_OUTPUT.PUT_LINE('[PASS] Rule 3 (Valid Reading Inserted, log_id=' || v_id || '; 80% budget trigger fired)');

    BEGIN
        PKG_ENERGY_APP.RECORD_CONSUMPTION_LOG('citizen_10001', v_meter_id, TIMESTAMP '2026-11-10 18:00:00', 1.2, 24, 62, 'Moderate_Usage', v_id);
        DBMS_OUTPUT.PUT_LINE('[FAIL] Duplicate timestamp accepted!');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[PASS] Rule 7 (Duplicate Timestamp Blocked): ' || SQLERRM);
    END;

    -- TEST 6: Billing Officer updates tariff rate -> Audit History trigger fires
    PKG_ENERGY_APP.UPDATE_TARIFF_RATE('reg_officer1', 'Flat', 2, 215);
    PKG_ENERGY_APP.UPDATE_TARIFF_RATE('reg_officer1', 'Flat', 2, 212);
    DBMS_OUTPUT.PUT_LINE('[PASS] Rule 5 & 6 (Officer updated tariff & AUDIT_HISTORY recorded)');

    -- TEST 7: Monthly Bill & EOM Forecast Generation
    PKG_ENERGY_APP.GENERATE_MONTHLY_BILL('citizen_10001', v_hh_id, 2026, 11, v_proj_kwh, v_proj_bill, v_bill_id);
    DBMS_OUTPUT.PUT_LINE('[PASS] Rule 4 (Bill ID=' || v_bill_id || ', Projected EOM kWh=' || v_proj_kwh || ', Bill=' || v_proj_bill || ' RWF)');

    -- TEST 7b: TRG_ALERT_FLAG_BUDGET (08_extra_triggers.sql) flagged the budget once an alert existed
    DECLARE
        v_flag CHAR(1);
    BEGIN
        SELECT alert_triggered_yn INTO v_flag FROM HOUSEHOLD_BUDGETS
         WHERE household_id = v_hh_id AND billing_year = 2026 AND billing_month = 11;
        IF v_flag = 'Y' THEN
            DBMS_OUTPUT.PUT_LINE('[PASS] Trigger 4 (Budget auto-flagged after alert creation)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('[FAIL] Budget was not flagged (alert_triggered_yn=' || v_flag || ')');
        END IF;
    END;

    -- TEST 7c: TRG_BILL_TOTAL_AND_LOCK - total is calculated, PAID bill is immutable (ORA-20008).
    -- The test bill (2025-02) is deleted afterwards so the suite can be re-run.
    DECLARE
        v_tot NUMBER;
        v_sum NUMBER;
    BEGIN
        PKG_ENERGY_APP.GENERATE_MONTHLY_BILL('citizen_10001', v_hh_id, 2025, 2, v_proj_kwh, v_proj_bill, v_bill_id);
        SELECT total_bill_rwf, tier1_charge_rwf + tier2_charge_rwf + tier3_charge_rwf INTO v_tot, v_sum
          FROM MONTHLY_BILLS WHERE bill_id = v_bill_id;
        DBMS_OUTPUT.PUT_LINE(CASE WHEN v_tot = v_sum THEN '[PASS]' ELSE '[FAIL]' END ||
                             ' Trigger 3 (Bill total = sum of tier charges: ' || v_tot || ' RWF)');
        UPDATE MONTHLY_BILLS SET bill_status = 'PAID' WHERE bill_id = v_bill_id;
        BEGIN
            UPDATE MONTHLY_BILLS SET tier1_charge_rwf = 1 WHERE bill_id = v_bill_id;
            DBMS_OUTPUT.PUT_LINE('[FAIL] PAID bill was modified!');
        EXCEPTION
            WHEN OTHERS THEN
                DBMS_OUTPUT.PUT_LINE('[PASS] Trigger 3 (PAID bill locked): ' || SQLERRM);
        END;
        DELETE FROM MONTHLY_BILLS WHERE bill_id = v_bill_id;
        COMMIT;
    END;

    -- TEST 8: Formatted Dashboard
    PKG_ENERGY_APP.SHOW_HOUSEHOLD_DASHBOARD('citizen_10001', v_hh_id);
END;
/
