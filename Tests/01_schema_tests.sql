SELECT COUNT(*) AS table_count FROM user_tables 
WHERE table_name IN ('FARMERS','HARVESTS','LOANS','REPAYMENTS',
                     'TRANSACTION_AUDIT','CREDIT_SCORES',
                     'PRICE_DEVIATION_ALERTS','SYSTEM_CONFIG');
-- Expected: 8