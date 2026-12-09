-- ============================================================================
-- PROJECT: Smart Medicine & Vaccine Tracking and Locator System (Kigali)
-- COURSE:  INSY 8311 - Database Development with PL/SQL
-- STUDENT: Senga Samuel Beni (24002) | Group E
-- FILE:    05_security_and_analytics.sql
-- PURPOSE: Least-privilege read-only user/role setup (kigali_ai_reader),
--          view-level SELECT grants, privilege verification, and executive
--          BI / analytical queries across Kigali districts
-- ============================================================================

SET DEFINE OFF;
SET SERVEROUTPUT ON SIZE UNLIMITED;

-- ----------------------------------------------------------------------------
-- 1. Least-Privilege Read-Only Account for AI Assistant & BI Reporting
--    Note: Run this block from a DBA/ADMIN connection (e.g., SYSTEM or ADMIN)
--          if KIGALI_MEDTRACK does not hold CREATE USER privilege.
-- ----------------------------------------------------------------------------
DECLARE
    v_user_exists NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_user_exists
    FROM all_users
    WHERE username = 'KIGALI_AI_READER';

    IF v_user_exists = 0 THEN
        EXECUTE IMMEDIATE 'CREATE USER kigali_ai_reader IDENTIFIED BY "MedTrack_AI_2026#" DEFAULT TABLESPACE users QUOTA 0M ON users';
        EXECUTE IMMEDIATE 'GRANT CREATE SESSION TO kigali_ai_reader';
        DBMS_OUTPUT.PUT_LINE('Created least-privilege user KIGALI_AI_READER with 0M tablespace quota.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('User KIGALI_AI_READER already exists.');
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('Note (User Creation): ' || SQLERRM ||
                             ' -> Run user creation as ADMIN/SYSTEM if needed, then re-run grants below.');
END;
/

-- ----------------------------------------------------------------------------
-- 2. Grant Read-Only Access Strictly on Analytical Views (Zero Base-Table DML)
-- ----------------------------------------------------------------------------
BEGIN
    EXECUTE IMMEDIATE 'GRANT SELECT ON kigali_medtrack.vw_kigali_stock_summary TO kigali_ai_reader';
    EXECUTE IMMEDIATE 'GRANT SELECT ON kigali_medtrack.vw_vaccine_coldchain_status TO kigali_ai_reader';
    EXECUTE IMMEDIATE 'GRANT SELECT ON kigali_medtrack.vw_monthly_movement_trends TO kigali_ai_reader';
    DBMS_OUTPUT.PUT_LINE('Granted view-only SELECT privileges to KIGALI_AI_READER.');
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('Grant warning: ' || SQLERRM);
END;
/

-- Verify Granted Object Privileges in Data Dictionary
SELECT grantee, table_name AS granted_view, privilege, grantable
FROM user_tab_privs
WHERE grantee = 'KIGALI_AI_READER'
ORDER BY table_name;

-- ----------------------------------------------------------------------------
-- 3. Executive Analytic 1: District-Level Stock Valuation & Share (%)
--    Uses analytic window functions SUM() OVER () and RANK()
-- ----------------------------------------------------------------------------
SELECT
    district_name,
    COUNT(DISTINCT pharmacy_id) AS verified_pharmacies,
    COUNT(DISTINCT medicine_code) AS distinct_medicines,
    SUM(net_available_units) AS total_net_units,
    ROUND(SUM(net_available_units * unit_price_rwf), 0) AS inventory_value_rwf,
    ROUND(
        100 * SUM(net_available_units) / NULLIF(SUM(SUM(net_available_units)) OVER (), 0),
        2
    ) AS kigali_stock_share_pct,
    RANK() OVER (ORDER BY SUM(net_available_units) DESC) AS supply_rank
FROM vw_kigali_stock_summary
WHERE is_verified = 'Y'
GROUP BY district_name
ORDER BY supply_rank;

-- ----------------------------------------------------------------------------
-- 4. Executive Analytic 2: Top 10 Most Available Essential Medicines in Kigali
-- ----------------------------------------------------------------------------
SELECT *
FROM (
    SELECT
        medicine_code,
        brand_name,
        generic_name,
        requires_prescription,
        COUNT(DISTINCT pharmacy_id) AS stocking_pharmacies,
        SUM(net_available_units) AS total_kigali_units,
        ROUND(AVG(unit_price_rwf), 0) AS avg_unit_price_rwf,
        MIN(unit_price_rwf) AS min_price_rwf,
        MAX(unit_price_rwf) AS max_price_rwf
    FROM vw_kigali_stock_summary
    WHERE is_verified = 'Y'
      AND stock_status IN ('AVAILABLE', 'LOW_STOCK')
    GROUP BY medicine_code, brand_name, generic_name, requires_prescription
    ORDER BY total_kigali_units DESC
)
WHERE ROWNUM <= 10;

-- ----------------------------------------------------------------------------
-- 5. Executive Analytic 3: Vaccine Cold-Chain Compliance & Excursion Summary
-- ----------------------------------------------------------------------------
SELECT
    district_name,
    vaccine_name,
    cold_chain_status,
    COUNT(*) AS batch_count,
    SUM(vials_available) AS total_vials,
    MIN(current_temp_c) AS min_recorded_temp_c,
    MAX(current_temp_c) AS max_recorded_temp_c
FROM vw_vaccine_coldchain_status
GROUP BY district_name, vaccine_name, cold_chain_status
ORDER BY district_name, cold_chain_status DESC;

-- ----------------------------------------------------------------------------
-- 6. Executive Analytic 4: Stock Movement Trends & Audit Activity Summary
-- ----------------------------------------------------------------------------
SELECT
    movement_month,
    movement_type,
    transaction_count,
    total_units_moved
FROM vw_monthly_movement_trends
ORDER BY movement_month DESC, total_units_moved DESC;

SELECT
    table_name,
    operation_type,
    COUNT(*) AS total_audited_events,
    MIN(changed_at) AS first_event_ts,
    MAX(changed_at) AS latest_event_ts
FROM audit_log
GROUP BY table_name, operation_type
ORDER BY total_audited_events DESC;