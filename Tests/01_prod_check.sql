-- 1. Confirm all 13 core AgriFin tables exist (excluding ETL/legacy tables)
SELECT COUNT(*) AS agrifin_table_count 
FROM user_tables 
WHERE table_name IN ('MARKETS','COMMODITIES','MARKET_PRICE_BENCHMARKS',
                     'FARMERS','HARVESTS','LOANS',
                     'REPAYMENTS','TRANSACTION_AUDIT','CREDIT_SCORES',
                     'PRICE_DEVIATION_ALERTS','SYSTEM_CONFIG','USER_ROLES','USER_ACCOUNTS');
-- Expected: 13

-- 2. Verify ZERO KIVU_FLAG columns exist anywhere (Anti-AI Trap Check)
SELECT table_name, column_name 
FROM user_tab_columns 
WHERE column_name = 'KIVU_FLAG';
-- Expected: 0 rows

-- 3. Confirm all PK/FK constraints are properly named and active
SELECT constraint_name, constraint_type, table_name, status
FROM user_constraints 
WHERE table_name IN ('FARMERS','LOANS','HARVESTS') 
AND constraint_type IN ('P','R')
ORDER BY table_name, constraint_type;
-- Expected: PK_FARMERS, FK_HARVEST_FARMER, etc. all ENABLED

-- 4. Verify CHECK constraints enforce business rules at DB level
SELECT table_name, search_condition 
FROM user_constraints 
WHERE constraint_type = 'C' 
AND table_name IN ('LOANS','FARMERS','HARVESTS')
ORDER BY table_name;
-- Should show: interest_rate BETWEEN 0 AND 0.15, status IN (...), etc.

-- 5. Confirm seed data loaded correctly
SELECT param_name, param_value FROM system_config ORDER BY param_name;
SELECT role_name FROM user_roles ORDER BY role_id;
-- Expected: 5 config params + 3 roles