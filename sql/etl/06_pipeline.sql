
-- PIPELINE: one procedure that runs the whole ETL in order
-- (reference -> harvest -> losses) and prints a load report.


CREATE OR REPLACE PROCEDURE run_pipeline IS
    v_run_id     NUMBER;
    v_read       NUMBER;
    v_rejected   NUMBER;
    v_losses     NUMBER;
    v_existing   NUMBER;
    v_start_time NUMBER := DBMS_UTILITY.GET_TIME;   -- in 1/100 s
    v_who        VARCHAR2(50) :=
                     NVL(SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER'), USER);
BEGIN
    -- Numbers in the CSV use '.' for decimals
    EXECUTE IMMEDIATE 'ALTER SESSION SET NLS_NUMERIC_CHARACTERS = ''.,''';

    -- The survey is loaded once only
    SELECT COUNT(*) INTO v_existing FROM harvest_records WHERE entered_by IS NULL;
    IF v_existing > 0 THEN
        RAISE_APPLICATION_ERROR(-20010,
            'The survey is already loaded. Run 99_drop_all.sql to start again.');
    END IF;

    INSERT INTO load_runs (run_by) VALUES (v_who)
    RETURNING run_id INTO v_run_id;

    -- The three steps, in order
    pkg_load.load_reference;
    pkg_load.load_harvest(v_run_id, v_read, v_rejected);
    pkg_load.load_losses(v_losses);

    UPDATE load_runs
    SET    finished_at   = SYSDATE,
           rows_read     = v_read,
           rows_loaded   = v_read - v_rejected,
           rows_rejected = v_rejected
    WHERE  run_id = v_run_id;
    COMMIT;

    -- The load report
    DBMS_OUTPUT.PUT_LINE('Load run ' || v_run_id || ' by ' || v_who);
    DBMS_OUTPUT.PUT_LINE('Rows read from staging ...... ' || v_read);
    DBMS_OUTPUT.PUT_LINE('Rows loaded (plots) ......... ' || (v_read - v_rejected));
    DBMS_OUTPUT.PUT_LINE('Rows rejected ............... ' || v_rejected);
    DBMS_OUTPUT.PUT_LINE('Rejected by reason:');
    FOR r IN (SELECT reason, COUNT(*) AS how_many
              FROM   load_rejects
              WHERE  run_id = v_run_id
              GROUP  BY reason
              ORDER  BY how_many DESC) LOOP
        DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.reason, 20, '.') || ' ' || r.how_many);
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Loss records (farmer-crop) .. ' || v_losses);
    DBMS_OUTPUT.PUT_LINE('Finished in '
        || ROUND((DBMS_UTILITY.GET_TIME - v_start_time) / 100) || ' s'
        || ' (BULK COLLECT LIMIT 1000, FORALL SAVE EXCEPTIONS)');
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;          -- nothing half-loaded stays behind
        RAISE;             -- show the real error
END run_pipeline;
/

-- Run it:
SET SERVEROUTPUT ON
EXEC run_pipeline

-- A few rejected rows and why
SELECT source_row_id, reason, raw_district, raw_crop, raw_value
FROM   load_rejects
WHERE  TO_NUMBER(source_row_id) > 900000
ORDER  BY source_row_id;
