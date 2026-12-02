WHENEVER SQLERROR EXIT SQL.SQLCODE
SET SERVEROUTPUT ON

DECLARE
    v_session_user VARCHAR2(128) := SYS_CONTEXT('USERENV', 'SESSION_USER');
BEGIN
    IF v_session_user <> 'AGRIFIN_ETL_TEST' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Run only as AGRIFIN_ETL_TEST.');
    END IF;
END;
/

BEGIN
    agrifin_etl_pkg.load_and_validate_prices;
    agrifin_etl_pkg.load_and_validate_prices;
END;
/

DECLARE
    v_latest_run       NUMBER;
    v_raw_count       PLS_INTEGER;
    v_staged_count    PLS_INTEGER;
    v_clean_count     PLS_INTEGER;
    v_rejected_count  PLS_INTEGER;
    v_validated_count PLS_INTEGER;
    v_log_count       PLS_INTEGER;
    v_recent_log      PLS_INTEGER;
    v_recent_runs     PLS_INTEGER;
    v_duplicate_count PLS_INTEGER;
    v_conflict_count  PLS_INTEGER;
    v_price_types     PLS_INTEGER;
BEGIN
    SELECT MAX(etl_run_id)
    INTO v_latest_run
    FROM stg_wfp_prices;

    SELECT COUNT(*) INTO v_raw_count FROM raw_wfp_prices;
    SELECT COUNT(*) INTO v_staged_count FROM stg_wfp_prices;
    SELECT COUNT(*) INTO v_clean_count FROM clean_wfp_prices;

    SELECT COUNT(*)
    INTO v_rejected_count
    FROM stg_wfp_prices
    WHERE etl_run_id = v_latest_run
      AND load_status = 'REJECTED';

    SELECT COUNT(*)
    INTO v_validated_count
    FROM stg_wfp_prices
    WHERE etl_run_id = v_latest_run
      AND load_status = 'VALIDATED';

    SELECT COUNT(*)
    INTO v_log_count
    FROM etl_wfp_price_rejections
    WHERE etl_run_id = v_latest_run;

    SELECT COUNT(*)
    INTO v_recent_log
    FROM etl_wfp_price_rejections
    WHERE etl_run_id IN (v_latest_run - 1, v_latest_run);

    SELECT COUNT(DISTINCT etl_run_id)
    INTO v_recent_runs
    FROM etl_wfp_price_rejections
    WHERE etl_run_id IN (v_latest_run - 1, v_latest_run);

    SELECT COUNT(*)
    INTO v_duplicate_count
    FROM etl_wfp_price_rejections
    WHERE etl_run_id IN (v_latest_run - 1, v_latest_run)
      AND reject_reason = 'Duplicate WFP observation: identical key and price';

    SELECT COUNT(*)
    INTO v_conflict_count
    FROM etl_wfp_price_rejections
    WHERE etl_run_id IN (v_latest_run - 1, v_latest_run)
      AND reject_reason = 'Conflicting WFP observation: same key, different price';

    SELECT COUNT(DISTINCT r.pricetype)
    INTO v_price_types
    FROM stg_wfp_prices s
    JOIN raw_wfp_prices r
      ON r.raw_id = s.source_raw_id
    WHERE s.etl_run_id = v_latest_run
      AND s.load_status = 'VALIDATED';

    IF v_raw_count <> 6 OR v_staged_count <> 6 THEN
        RAISE_APPLICATION_ERROR(-20002, 'Fixture should produce six raw and staging rows.');
    END IF;

    IF v_clean_count <> 2 OR v_validated_count <> 2 OR v_rejected_count <> 4 THEN
        RAISE_APPLICATION_ERROR(-20003, 'Expected two validated and four rejected rows.');
    END IF;

    IF v_log_count <> 4 THEN
        RAISE_APPLICATION_ERROR(-20004, 'Latest run should persist all four rejects.');
    END IF;

    IF v_recent_log <> 8 OR v_recent_runs <> 2 THEN
        RAISE_APPLICATION_ERROR(-20005, 'Reject history did not persist across both fixture runs.');
    END IF;

    IF v_duplicate_count <> 4 OR v_conflict_count <> 4 THEN
        RAISE_APPLICATION_ERROR(-20006, 'Expected duplicate and conflicting groups to be rejected on both runs.');
    END IF;

    IF v_price_types <> 2 THEN
        RAISE_APPLICATION_ERROR(-20007, 'Wholesale and retail observations must remain distinct and valid.');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS: 6 fixture rows, 4 rejects, 2 valid price types; rejection history persisted across 2 runs.'
    );
END;
/

SELECT etl_run_id, reject_reason, COUNT(*) AS rejected_rows
FROM etl_wfp_price_rejections
GROUP BY etl_run_id, reject_reason
ORDER BY etl_run_id, reject_reason;
