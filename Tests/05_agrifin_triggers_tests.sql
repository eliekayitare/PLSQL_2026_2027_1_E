-- 1. Confirm all 7 triggers exist and are ENABLED
SELECT trigger_name, table_name, status 
FROM user_triggers 
WHERE trigger_name IN (
    'TRG_AUDIT_FINANCIAL_CHANGES',
    'TRG_CHECK_FARMER_ACTIVE',
    'TRG_CHECK_FARMER_ACTIVE_LOANS',
    'TRG_ENFORCE_LOAN_LIMIT',
    'TRG_SET_INTEREST_RATE',
    'TRG_UPDATE_CREDIT_SCORE',
    'TRG_VALIDATE_HARVEST_PRICE'
)
ORDER BY trigger_name;

-- 2. Verify NO COMMIT/ROLLBACK in any trigger body
SELECT name AS trigger_name, line, text
FROM user_source 
WHERE type = 'TRIGGER'
AND name IN (
    'TRG_AUDIT_FINANCIAL_CHANGES',
    'TRG_CHECK_FARMER_ACTIVE',
    'TRG_CHECK_FARMER_ACTIVE_LOANS',
    'TRG_ENFORCE_LOAN_LIMIT',
    'TRG_SET_INTEREST_RATE',
    'TRG_UPDATE_CREDIT_SCORE',
    'TRG_VALIDATE_HARVEST_PRICE'
)
AND TRIM(text) NOT LIKE '--%'
AND (UPPER(text) LIKE '%COMMIT%' OR UPPER(text) LIKE '%ROLLBACK%')
ORDER BY name, line;
-- Expected: 0 rows

-- 3. Test BR1: Try inserting harvest for inactive farmer
-- (Create test farmer with status='INACTIVE' first)
-- Expected: ORA-20001 error with contextual message

-- 4. Test BR4: Insert loan and verify interest_rate was auto-set
SELECT loan_id, interest_rate
FROM loans
ORDER BY loan_id DESC
FETCH FIRST 1 ROW ONLY;
-- Expected: Rate ≤ 0.15, matches fn_calc_interest_rate output