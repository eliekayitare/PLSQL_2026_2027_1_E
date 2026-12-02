SELECT 'EXTERNAL' AS layer, COUNT(*) AS cnt FROM ext_wfp_prices
UNION ALL SELECT 'STAGING', COUNT(*) FROM stg_wfp_prices
UNION ALL SELECT 'CLEAN', COUNT(*) FROM clean_wfp_prices
UNION ALL SELECT 'VALIDATED', COUNT(*) FROM stg_wfp_prices WHERE load_status='VALIDATED'
UNION ALL SELECT 'REJECTED', COUNT(*) FROM stg_wfp_prices WHERE load_status='REJECTED';