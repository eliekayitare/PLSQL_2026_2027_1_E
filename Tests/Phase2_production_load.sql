-- Run only after both isolated-schema test scripts pass.
-- This replaces LECTURER raw/staging/clean rows and the ETL package commits.
WHENEVER SQLERROR EXIT SQL.SQLCODE
ACCEPT confirm_load CHAR PROMPT 'Type YES to reload LECTURER from the WFP CSV: '
SET SERVEROUTPUT ON

DECLARE
    v_session_user VARCHAR2(128) := SYS_CONTEXT('USERENV', 'SESSION_USER');
BEGIN
    IF v_session_user <> 'LECTURER' THEN
        RAISE_APPLICATION_ERROR(-20020, 'Connect as LECTURER for the final load.');
    END IF;

    IF UPPER(TRIM('&&confirm_load')) <> 'YES' THEN
        RAISE_APPLICATION_ERROR(-20021, 'Load cancelled; type YES to proceed.');
    END IF;
END;
/

BEGIN
    agrifin_etl_pkg.load_and_validate_prices;
END;
/

DECLARE
    v_latest_run        NUMBER;
    v_external_count    PLS_INTEGER;
    v_raw_count         PLS_INTEGER;
    v_staged_count      PLS_INTEGER;
    v_clean_count       PLS_INTEGER;
    v_validated_count   PLS_INTEGER;
    v_rejected_count    PLS_INTEGER;
    v_logged_count      PLS_INTEGER;
    v_missing_log_count PLS_INTEGER;
    v_outlier_count     PLS_INTEGER;
BEGIN
    SELECT MAX(etl_run_id) INTO v_latest_run FROM stg_wfp_prices;
    SELECT COUNT(*) INTO v_external_count FROM ext_wfp_prices;
    SELECT COUNT(*) INTO v_raw_count FROM raw_wfp_prices;
    SELECT COUNT(*) INTO v_staged_count FROM stg_wfp_prices;
    SELECT COUNT(*) INTO v_clean_count FROM clean_wfp_prices;

    SELECT COUNT(*) INTO v_validated_count
    FROM stg_wfp_prices
    WHERE etl_run_id = v_latest_run AND load_status = 'VALIDATED';

    SELECT COUNT(*) INTO v_rejected_count
    FROM stg_wfp_prices
    WHERE etl_run_id = v_latest_run AND load_status = 'REJECTED';

    SELECT COUNT(*) INTO v_logged_count
    FROM etl_wfp_price_rejections
    WHERE etl_run_id = v_latest_run;

    SELECT COUNT(*) INTO v_missing_log_count
    FROM stg_wfp_prices s
    LEFT JOIN etl_wfp_price_rejections r
      ON r.etl_run_id = s.etl_run_id
     AND r.source_raw_id = s.source_raw_id
    WHERE s.etl_run_id = v_latest_run
      AND s.load_status = 'REJECTED'
      AND r.rejection_id IS NULL;

    SELECT COUNT(*) INTO v_outlier_count
    FROM stg_wfp_prices
    WHERE etl_run_id = v_latest_run
      AND reject_reason = 'Price outlier (>50k RWF)';

    IF v_external_count <> 157793 OR v_raw_count <> v_external_count
       OR v_staged_count <> v_raw_count THEN
        RAISE_APPLICATION_ERROR(-20022, 'Expected 157793 external, raw, and staging rows.');
    END IF;

    IF v_clean_count <> 157359 OR v_clean_count <> v_validated_count THEN
        RAISE_APPLICATION_ERROR(-20023, 'Expected 157359 clean rows matching validated staging.');
    END IF;

    IF v_rejected_count <> 434 OR v_outlier_count <> 434 THEN
        RAISE_APPLICATION_ERROR(-20024, 'Expected 434 outlier rejects for the current source.');
    END IF;

    IF v_logged_count <> v_rejected_count OR v_missing_log_count <> 0 THEN
        RAISE_APPLICATION_ERROR(-20025, 'Every rejected row must be in the persistent rejection log.');
    END IF;

    DBMS_OUTPUT.PUT_LINE('PASS: final LECTURER ETL counts and durable rejection log verified.');
END;
/

SELECT 'EXTERNAL' AS layer, COUNT(*) AS row_count FROM ext_wfp_prices
UNION ALL SELECT 'RAW', COUNT(*) FROM raw_wfp_prices
UNION ALL SELECT 'STAGING', COUNT(*) FROM stg_wfp_prices
UNION ALL SELECT 'CLEAN', COUNT(*) FROM clean_wfp_prices;

SELECT etl_run_id, reject_reason, COUNT(*) AS rejected_rows
FROM etl_wfp_price_rejections
GROUP BY etl_run_id, reject_reason
ORDER BY etl_run_id, reject_reason;
