-- Step 1: Verify Package Status (Safety Check)
SELECT object_type, status 
FROM user_objects 
WHERE object_name = 'AGRIFIN_ETL_PKG' 
ORDER BY object_type;

--Step 2: Run the ETL Load (Phase 2 Core Task)
SET SERVEROUTPUT ON;
BEGIN
    agrifin_etl_pkg.load_and_validate_prices;
END;
/

-- Verify the raw, audit/staging, and curated warehouse layers.
SELECT COUNT(*) AS external_source_rows FROM ext_wfp_prices;
SELECT COUNT(*) AS raw_rows FROM raw_wfp_prices;
SELECT load_status, COUNT(*) AS rows_by_status
FROM stg_wfp_prices
GROUP BY load_status
ORDER BY load_status;
SELECT COUNT(*) AS clean_rows FROM clean_wfp_prices;

-- Verify Baseline:quick check to ensure nothing broke during the load:
SELECT 'EXTERNAL' AS layer, COUNT(*) AS cnt FROM ext_wfp_prices
UNION ALL SELECT 'RAW', COUNT(*) FROM raw_wfp_prices
UNION ALL SELECT 'STAGING', COUNT(*) FROM stg_wfp_prices
UNION ALL SELECT 'CLEAN', COUNT(*) FROM clean_wfp_prices;

SELECT object_type, status 
FROM user_objects 
WHERE object_name = 'AGRIFIN_VALIDATION_FNS' 
ORDER BY object_type;