-- Run only as AGRIFIN_ETL_TEST after Phase2_duplicate_rejection_tests.sql.
-- This switches the synonym to the real WFP CSV, then replaces test-schema
-- raw/staging/clean rows with the full source load. The rejection log remains.
WHENEVER SQLERROR EXIT SQL.SQLCODE
SET SERVEROUTPUT ON

DECLARE
    v_session_user VARCHAR2(128) := SYS_CONTEXT('USERENV', 'SESSION_USER');
BEGIN
    IF v_session_user <> 'AGRIFIN_ETL_TEST' THEN
        RAISE_APPLICATION_ERROR(-20010, 'Run only as AGRIFIN_ETL_TEST.');
    END IF;
END;
/

CREATE OR REPLACE SYNONYM ext_wfp_prices FOR ext_wfp_prices_source;
ALTER PACKAGE agrifin_etl_pkg COMPILE BODY;

BEGIN
    agrifin_etl_pkg.load_and_validate_prices;
END;
/

DECLARE
    v_latest_run       NUMBER;
    v_external_count   PLS_INTEGER;
    v_raw_count        PLS_INTEGER;
    v_staged_count     PLS_INTEGER;
    v_clean_count      PLS_INTEGER;
    v_validated_count  PLS_INTEGER;
    v_rejected_count   PLS_INTEGER;
    v_logged_count     PLS_INTEGER;
    v_missing_log_count PLS_INTEGER;
    v_outlier_count    PLS_INTEGER;
    v_duplicate_count  PLS_INTEGER;
    v_fixture_log_count PLS_INTEGER;
    v_fixture_raw_count PLS_INTEGER;
BEGIN
    SELECT MAX(etl_run_id)
    INTO v_latest_run
    FROM stg_wfp_prices;

    SELECT COUNT(*) INTO v_external_count FROM ext_wfp_prices_source;
    SELECT COUNT(*) INTO v_raw_count FROM raw_wfp_prices;
    SELECT COUNT(*) INTO v_staged_count FROM stg_wfp_prices;
    SELECT COUNT(*) INTO v_clean_count FROM clean_wfp_prices;

    SELECT COUNT(*)
    INTO v_validated_count
    FROM stg_wfp_prices
    WHERE etl_run_id = v_latest_run
      AND load_status = 'VALIDATED';

    SELECT COUNT(*)
    INTO v_rejected_count
    FROM stg_wfp_prices
    WHERE etl_run_id = v_latest_run
      AND load_status = 'REJECTED';

    SELECT COUNT(*)
    INTO v_logged_count
    FROM etl_wfp_price_rejections
    WHERE etl_run_id = v_latest_run;

    SELECT COUNT(*)
    INTO v_missing_log_count
    FROM stg_wfp_prices s
    LEFT JOIN etl_wfp_price_rejections r
      ON r.etl_run_id = s.etl_run_id
     AND r.source_raw_id = s.source_raw_id
    WHERE s.etl_run_id = v_latest_run
      AND s.load_status = 'REJECTED'
      AND r.rejection_id IS NULL;

    SELECT COUNT(*)
    INTO v_outlier_count
    FROM stg_wfp_prices
    WHERE etl_run_id = v_latest_run
      AND reject_reason = 'Price outlier (>50k RWF)';

    SELECT COUNT(*)
    INTO v_duplicate_count
    FROM etl_wfp_price_rejections
    WHERE etl_run_id = v_latest_run
      AND reject_reason IN (
          'Duplicate WFP observation: identical key and price',
          'Conflicting WFP observation: same key, different price'
      );

    SELECT COUNT(*)
    INTO v_fixture_log_count
    FROM etl_wfp_price_rejections
    WHERE reject_reason IN (
        'Duplicate WFP observation: identical key and price',
        'Conflicting WFP observation: same key, different price'
    );

    SELECT COUNT(*)
    INTO v_fixture_raw_count
    FROM raw_wfp_prices
    WHERE market_id IN (9001, 9002, 9003);

    IF v_external_count <> 157793 OR v_raw_count <> v_external_count
       OR v_staged_count <> v_raw_count THEN
        RAISE_APPLICATION_ERROR(-20011, 'Expected 157793 external, raw, and staging rows.');
    END IF;

    IF v_clean_count <= 10000 OR v_clean_count <> v_validated_count THEN
        RAISE_APPLICATION_ERROR(-20012, 'Clean count must exceed 10000 and match validated staging.');
    END IF;

    IF v_clean_count <> 157359 THEN
        RAISE_APPLICATION_ERROR(-20016, 'Expected 157359 clean rows for the current WFP source file.');
    END IF;

    IF v_rejected_count <> 434 OR v_outlier_count <> 434 THEN
        RAISE_APPLICATION_ERROR(-20013, 'Expected the 434 existing >50k RWF outliers to remain rejected.');
    END IF;

    IF v_logged_count <> v_rejected_count OR v_missing_log_count <> 0 THEN
        RAISE_APPLICATION_ERROR(-20014, 'Every rejected row must be present in the persistent log.');
    END IF;

    IF v_duplicate_count <> 0 OR v_fixture_log_count < 8 THEN
        RAISE_APPLICATION_ERROR(-20015, 'Real data duplicates or prior fixture rejection history did not match expectations.');
    END IF;

    IF v_fixture_raw_count <> 0 THEN
        RAISE_APPLICATION_ERROR(-20017, 'Fixture rows remain in the full-source raw table.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS: full source counts, 434 outlier rejects, clean threshold, and durable prior-run fixture log.'
    );
END;
/

SELECT 'EXTERNAL' AS layer, COUNT(*) AS row_count FROM ext_wfp_prices_source
UNION ALL SELECT 'RAW', COUNT(*) FROM raw_wfp_prices
UNION ALL SELECT 'STAGING', COUNT(*) FROM stg_wfp_prices
UNION ALL SELECT 'CLEAN', COUNT(*) FROM clean_wfp_prices;

SELECT etl_run_id, reject_reason, COUNT(*) AS rejected_rows
FROM etl_wfp_price_rejections
GROUP BY etl_run_id, reject_reason
ORDER BY etl_run_id, reject_reason;
