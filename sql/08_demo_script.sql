SET DEFINE OFF;
-- ============================================================================
-- INSY 8311 Final Project: Refugee Displacement Tracker
-- File: 08_demo_script.sql
-- Purpose: Step-by-step SQL Developer demo script mirroring the lecturer's
--          14-step final demo video. Run each section live during your defense!
-- ============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 140;

-- ============================================================================
-- DEMO STEP 4: Prove 12 core tables + PK, FK, and CHECK constraints exist
-- ============================================================================
SELECT table_name,
       COUNT(CASE WHEN constraint_type = 'P' THEN 1 END) AS pk,
       COUNT(CASE WHEN constraint_type = 'R' THEN 1 END) AS fk,
       COUNT(CASE WHEN constraint_type = 'C' THEN 1 END) AS chk
  FROM user_constraints
 WHERE table_name IN (
       'ROLES','ROLE_PERMISSIONS','REGIONS','COUNTRIES','APP_USERS',
       'POPULATION_CATEGORIES','DISPLACEMENT_RECORDS','COUNTRY_ANNUAL_SUMMARY',
       'DISPLACEMENT_ALERTS','DISPLACEMENT_PREDICTIONS','PREDICTION_EVAL','AUDIT_LOG'
 )
 GROUP BY table_name
 ORDER BY table_name;

-- ============================================================================
-- DEMO STEP 5: Load real UNHCR data (24,487 staged rows) & show reject report
-- ============================================================================
EXEC pkg_load.run_load(p_user_id => 1);

-- Show sample rejected rows preserved with their exact reason (never deleted!)
SELECT reject_reason, raw_year, raw_origin_code, raw_asylum_code, raw_refugees
  FROM load_rejects
 WHERE ROWNUM <= 6;

-- ============================================================================
-- DEMO STEP 6: Break business rules on purpose, then run a valid submission
-- ============================================================================
-- 6a. Rule R1 violation: negative refugee count -> ORA-20005
DECLARE
    v_id NUMBER;
BEGIN
    pkg_officer.submit_record(
        p_user_id => 2, p_stat_year => 2026,
        p_origin_code => 'COD', p_asylum_code => 'RWA',
        p_refugees => -500, p_record_id => v_id
    );
END;
/

-- 6b. Rule R7 violation: >50% jump above 2025 approved DRC->RWA (64,192) -> ORA-20008
DECLARE
    v_id NUMBER;
BEGIN
    pkg_officer.submit_record(
        p_user_id => 2, p_stat_year => 2026,
        p_origin_code => 'COD', p_asylum_code => 'RWA',
        p_refugees => 120000, p_record_id => v_id
    );
END;
/

-- 6c. Valid submission by officer_kigali (user 2): 76,000 (+18.4% YoY, +26.2% above 2026 forecast!)
--     Saves with status PENDING_REVIEW AND triggers automatic PREDICTION_BREACH alert!
DECLARE
    v_id NUMBER;
BEGIN
    pkg_officer.submit_record(
        p_user_id => 2, p_stat_year => 2026,
        p_origin_code => 'COD', p_asylum_code => 'RWA',
        p_refugees => 76000, p_asylum_seekers => 16000, p_record_id => v_id
    );
END;
/

-- ============================================================================
-- DEMO STEP 7: Show inactive accounts & wrong roles are stopped in PL/SQL
-- ============================================================================
-- 7a. User 4 (officer_inactive) is INACTIVE -> ORA-20002
DECLARE
    v_id NUMBER;
BEGIN
    pkg_officer.submit_record(
        p_user_id => 4, p_stat_year => 2026,
        p_origin_code => 'BDI', p_asylum_code => 'RWA',
        p_refugees => 52000, p_record_id => v_id
    );
END;
/

-- 7b. User 5 (analyst_donor) has DONOR_ANALYST role (read-only) -> ORA-20003
EXEC pkg_officer.approve_record(p_user_id => 5, p_record_id => 1);

-- 7c. User 2 (officer_kigali, assigned RWA) tries to submit for Uganda (UGA) -> ORA-20004
DECLARE
    v_id NUMBER;
BEGIN
    pkg_officer.submit_record(
        p_user_id => 2, p_stat_year => 2026,
        p_origin_code => 'SDN', p_asylum_code => 'UGA',
        p_refugees => 95000, p_record_id => v_id
    );
END;
/

-- 7d. Active Admin (user 1, admin_kelly) approves the pending 2026 DRC->RWA record -> SUCCEEDS!
DECLARE
    v_rec_id NUMBER;
BEGIN
    SELECT record_id INTO v_rec_id
      FROM displacement_records
     WHERE stat_year = 2026 AND origin_code = 'COD' AND asylum_code = 'RWA';
    pkg_officer.approve_record(p_user_id => 1, p_record_id => v_rec_id);
END;
/

-- ============================================================================
-- DEMO STEP 8: Show all 4 automatic triggers + 2 audit triggers
-- ============================================================================
-- Show the automatic PREDICTION_BREACH alert created by trg_disp_surge_alert
SELECT alert_type, origin_code, asylum_code, baseline_val AS forecast, actual_val, pct_change, severity, alert_message
  FROM displacement_alerts
 ORDER BY alert_id DESC
 FETCH FIRST 3 ROWS ONLY;

-- Show automatic summary update in COUNTRY_ANNUAL_SUMMARY by trg_disp_update_summary
SELECT stat_year, asylum_code, total_refugees, total_asylum_seekers, total_displaced, origin_count
  FROM country_annual_summary
 WHERE asylum_code = 'RWA'
 ORDER BY stat_year;

-- List all 6 triggers
SELECT trigger_name, triggering_event, table_name, status
  FROM user_triggers
 ORDER BY table_name, trigger_name;

-- ============================================================================
-- DEMO STEP 9: Show the audit history (application user, action, when)
-- ============================================================================
SELECT TO_CHAR(changed_at, 'DD-MON HH24:MI:SS') AS changed_at,
       changed_by, action_type, table_name, record_id, new_value
  FROM audit_log
 ORDER BY audit_id DESC
 FETCH FIRST 6 ROWS ONLY;

-- ============================================================================
-- DEMO STEP 11: Show 2-method prediction comparison & stored 2026 forecasts
-- ============================================================================
SELECT scope_label, method_name, test_year, pairs_evaluated, mae_people, rmse_people, is_selected
  FROM prediction_eval
 ORDER BY scope_label, mae_people;

SELECT origin_code, asylum_code, forecast_year, method_name, predicted_refugees
  FROM displacement_predictions
 WHERE asylum_code = 'RWA'
 ORDER BY predicted_refugees DESC;

-- ============================================================================
-- DEMO STEP 14: Live Rule Change (Example: Instructor asks to lower R7 from 50% to 30%)
-- ============================================================================
/*
-- 1. Edit c_approval_jump_pct in pkg_rules from 50 to 30 and recompile:
--    c_approval_jump_pct CONSTANT NUMBER := 30;  -- was 50 (Rule R7)
-- 2. Test BDI -> RWA (2025 approved = 50,746):
--    +35% (68,500) is now BLOCKED by ORA-20008, while +20% (60,900) PASSES!
DECLARE
    v_id NUMBER;
BEGIN
    pkg_officer.submit_record(
        p_user_id => 2, p_stat_year => 2026,
        p_origin_code => 'BDI', p_asylum_code => 'RWA',
        p_refugees => 68500, p_record_id => v_id
    );
END;
/
*/
