-- ETL package (run as EQ_APP)
--   extract_file   : load external CSV into eq_raw
--   transform_load : validate/convert eq_raw into earthquakes, log rejects to eq_rejects
--   print_report   : print load summary
--
-- Error codes:
--   -20101 invalid file name          -20104 load run does not exist
--   -20102 file had no rows           -20105 load already processed
--   -20103 file could not be read

CREATE OR REPLACE PACKAGE pkg_etl AS

    FUNCTION  extract_file   (p_file_name IN VARCHAR2) RETURN NUMBER;
    PROCEDURE transform_load (p_load_id   IN NUMBER);
    PROCEDURE print_report   (p_load_id   IN NUMBER);
    PROCEDURE run_full_load  (p_file_name IN VARCHAR2);

END pkg_etl;
/

CREATE OR REPLACE PACKAGE BODY pkg_etl AS

    c_batch_size CONSTANT PLS_INTEGER := 5000;

    -- Cache region_text -> region_id to avoid repeated lookups per row
    TYPE t_id_cache IS TABLE OF NUMBER INDEX BY VARCHAR2(400);
    g_region_cache t_id_cache;

    e_file_error EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_file_error, -29913);   -- error reading external table

    -- Parse number, returning NULL if empty or invalid
    FUNCTION to_num(p_txt IN VARCHAR2) RETURN NUMBER IS
    BEGIN
        IF TRIM(p_txt) IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN TO_NUMBER(TRIM(p_txt));
    EXCEPTION
        WHEN VALUE_ERROR OR INVALID_NUMBER THEN
            RETURN NULL;
    END to_num;

    -- Parse USGS ISO-8601 UTC timestamp ('2015-04-25T06:11:25.950Z')
    FUNCTION to_ts(p_txt IN VARCHAR2) RETURN TIMESTAMP IS
    BEGIN
        IF TRIM(p_txt) IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN TO_TIMESTAMP(TRIM(p_txt), 'YYYY-MM-DD"T"HH24:MI:SS.FF"Z"');
    EXCEPTION
        WHEN OTHERS THEN      -- any of the date-format errors (ORA-018xx)
            RETURN NULL;
    END to_ts;

    -- Extract region name from USGS place string
    FUNCTION parse_region(p_place IN VARCHAR2) RETURN VARCHAR2 IS
        v_place  VARCHAR2(400) := TRIM(p_place);
        v_region VARCHAR2(400);
    BEGIN
        IF v_place IS NULL THEN
            RETURN 'Unknown';
        END IF;

        IF INSTR(v_place, ',', -1) > 0 THEN
            v_region := TRIM(SUBSTR(v_place, INSTR(v_place, ',', -1) + 1));
        ELSE
            v_region := REGEXP_REPLACE(v_place, '^[0-9.]+ ?km [NSEW]{1,3} of ', '');
        END IF;

        RETURN NVL(SUBSTR(v_region, 1, 150), 'Unknown');
    END parse_region;

    -- Resolve region_text to region_id via cache, region_aliases, or regions
    FUNCTION get_region_id(p_region_text IN VARCHAR2) RETURN NUMBER IS
        v_id NUMBER;
    BEGIN
        IF g_region_cache.EXISTS(p_region_text) THEN
            RETURN g_region_cache(p_region_text);
        END IF;

        BEGIN
            SELECT region_id INTO v_id
            FROM   region_aliases
            WHERE  alias = p_region_text;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                BEGIN
                    SELECT region_id INTO v_id
                    FROM   regions
                    WHERE  region_name = p_region_text;
                EXCEPTION
                    WHEN NO_DATA_FOUND THEN
                        INSERT INTO regions (region_name)
                        VALUES (p_region_text)
                        RETURNING region_id INTO v_id;
                END;
        END;

        g_region_cache(p_region_text) := v_id;
        RETURN v_id;
    END get_region_id;

    -- =================================================================
    -- E: EXTRACT  file -> EQ_RAW
    -- =================================================================
    FUNCTION extract_file(p_file_name IN VARCHAR2) RETURN NUMBER IS
        v_load_id NUMBER;
        v_rows    NUMBER;
    BEGIN
        -- Only a plain file name is allowed (protects the dynamic SQL below)
        IF p_file_name IS NULL
           OR NOT REGEXP_LIKE(p_file_name, '^[A-Za-z0-9_.-]+\.csv$') THEN
            RAISE_APPLICATION_ERROR(-20101,
                'Invalid file name "' || p_file_name ||
                '". Give a plain .csv file name that is inside the EQ_DIR folder.');
        END IF;

        INSERT INTO load_runs (source_file, status)
        VALUES (p_file_name, 'EXTRACTED')
        RETURNING load_id INTO v_load_id;
        COMMIT;

        -- Point the external table at this file (DDL, so it commits)
        EXECUTE IMMEDIATE 'ALTER TABLE stg_eq_ext LOCATION (''' || p_file_name || ''')';

        -- Set-based copy: the fastest way to move a big file into a table
        INSERT /*+ APPEND */ INTO eq_raw (
            load_id, time_str, latitude, longitude, depth, mag, mag_type,
            nst, gap, dmin, rms, net, event_id, updated_str, place, event_type,
            horizontal_error, depth_error, mag_error, mag_nst, status,
            location_source, mag_source)
        SELECT v_load_id, time_str, latitude, longitude, depth, mag, mag_type,
               nst, gap, dmin, rms, net, event_id, updated_str, place, event_type,
               horizontal_error, depth_error, mag_error, mag_nst, status,
               location_source, mag_source
        FROM   stg_eq_ext;

        v_rows := SQL%ROWCOUNT;
        COMMIT;

        UPDATE load_runs SET rows_read = v_rows WHERE load_id = v_load_id;
        COMMIT;

        IF v_rows = 0 THEN
            RAISE_APPLICATION_ERROR(-20102,
                'File ' || p_file_name || ' was read but contained no data rows.');
        END IF;

        DBMS_OUTPUT.PUT_LINE('Extracted ' || v_rows || ' raw rows from ' ||
                             p_file_name || ' as load #' || v_load_id);
        RETURN v_load_id;

    EXCEPTION
        WHEN e_file_error THEN
            ROLLBACK;
            UPDATE load_runs SET status = 'FAILED', finished_at = SYSTIMESTAMP
            WHERE  load_id = v_load_id;
            COMMIT;
            RAISE_APPLICATION_ERROR(-20103,
                'Cannot read file ' || p_file_name ||
                ' from EQ_DIR. Check the file exists and the folder path is right. ' ||
                'Oracle said: ' || SQLERRM);
    END extract_file;

    -- =================================================================
    -- T + L: TRANSFORM and LOAD   EQ_RAW -> EARTHQUAKES / EQ_REJECTS
    -- =================================================================
    PROCEDURE transform_load(p_load_id IN NUMBER) IS

        -- version_rank = 1 is the newest copy of each event id in this load.
        -- Older copies (same id, earlier "updated" time) are duplicates.
        CURSOR c_raw IS
            SELECT r.*,
                   ROW_NUMBER() OVER (PARTITION BY TRIM(r.event_id)
                                      ORDER BY r.updated_str DESC, r.raw_id DESC) AS version_rank
            FROM   eq_raw r
            WHERE  r.load_id = p_load_id;

        TYPE t_raw_tab  IS TABLE OF c_raw%ROWTYPE;
        TYPE t_good_tab IS TABLE OF earthquakes%ROWTYPE INDEX BY PLS_INTEGER;
        TYPE t_bad_tab  IS TABLE OF eq_rejects%ROWTYPE  INDEX BY PLS_INTEGER;
        TYPE t_num_tab  IS TABLE OF NUMBER              INDEX BY PLS_INTEGER;

        l_raw          t_raw_tab;
        l_good         t_good_tab;
        l_bad          t_bad_tab;
        l_good_raw_ids t_num_tab;     -- raw_id of each row in l_good (same index)

        v_eq        earthquakes%ROWTYPE;
        v_empty_eq  earthquakes%ROWTYPE;
        v_reason    VARCHAR2(400);
        v_status    load_runs.status%TYPE;
        v_loaded    NUMBER := 0;
        v_rejected  NUMBER := 0;
        v_started   BOOLEAN := FALSE;   -- TRUE once this run has marked the load RUNNING

        e_bulk_errors EXCEPTION;
        PRAGMA EXCEPTION_INIT(e_bulk_errors, -24381);

        -- Nested helper: copy a raw row + reason into the reject collection
        PROCEDURE add_reject(p_row IN c_raw%ROWTYPE, p_reason IN VARCHAR2) IS
            v_rej eq_rejects%ROWTYPE;
        BEGIN
            v_rej.load_id       := p_load_id;
            v_rej.raw_id        := p_row.raw_id;
            v_rej.event_id_raw  := p_row.event_id;
            v_rej.time_raw      := p_row.time_str;
            v_rej.latitude_raw  := p_row.latitude;
            v_rej.longitude_raw := p_row.longitude;
            v_rej.depth_raw     := p_row.depth;
            v_rej.mag_raw       := p_row.mag;
            v_rej.place_raw     := p_row.place;
            v_rej.reject_reason := SUBSTR(p_reason, 1, 400);
            v_rej.rejected_at   := SYSTIMESTAMP;
            l_bad(l_bad.COUNT + 1) := v_rej;
        END add_reject;

    BEGIN
        -- 0. Check the load exists and has not been processed already
        BEGIN
            SELECT status INTO v_status FROM load_runs WHERE load_id = p_load_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20104, 'Load run #' || p_load_id || ' does not exist.');
        END;
        IF v_status <> 'EXTRACTED' THEN
            RAISE_APPLICATION_ERROR(-20105,
                'Load run #' || p_load_id || ' has status ' || v_status ||
                '. Only a freshly EXTRACTED load can be transformed.');
        END IF;

        UPDATE load_runs SET status = 'RUNNING' WHERE load_id = p_load_id;
        COMMIT;
        v_started := TRUE;

        -- USGS uses '.' as the decimal point, whatever this PC's language is
        EXECUTE IMMEDIATE q'[ALTER SESSION SET NLS_NUMERIC_CHARACTERS = '.,']';

        -- 1. Set-based: add any network / magnitude type we have never seen.
        --    LOWER() because the data mixes 'ml' and 'ML' for the same scale.
        INSERT INTO networks (network_code, network_name)
        SELECT DISTINCT LOWER(TRIM(r.net)), 'Auto-added by load #' || p_load_id
        FROM   eq_raw r
        WHERE  r.load_id = p_load_id
        AND    TRIM(r.net) IS NOT NULL
        AND    NOT EXISTS (SELECT 1 FROM networks n
                           WHERE n.network_code = LOWER(TRIM(r.net)));

        INSERT INTO magnitude_types (mag_type_code, description, is_moment_scale)
        SELECT DISTINCT LOWER(TRIM(r.mag_type)), 'Auto-added by load #' || p_load_id,
               CASE WHEN LOWER(TRIM(r.mag_type)) LIKE 'mw%' THEN 'Y' ELSE 'N' END
        FROM   eq_raw r
        WHERE  r.load_id = p_load_id
        AND    TRIM(r.mag_type) IS NOT NULL
        AND    NOT EXISTS (SELECT 1 FROM magnitude_types m
                           WHERE m.mag_type_code = LOWER(TRIM(r.mag_type)));
        COMMIT;

        -- 2. Row-by-row validation, fetched in batches with BULK COLLECT
        OPEN c_raw;
        LOOP
            FETCH c_raw BULK COLLECT INTO l_raw LIMIT c_batch_size;
            EXIT WHEN l_raw.COUNT = 0;

            l_good.DELETE;
            l_bad.DELETE;
            l_good_raw_ids.DELETE;

            FOR i IN 1 .. l_raw.COUNT LOOP
                v_eq     := v_empty_eq;
                v_reason := NULL;

                v_eq.event_id   := TRIM(l_raw(i).event_id);
                v_eq.event_time := to_ts(l_raw(i).time_str);
                v_eq.latitude   := to_num(l_raw(i).latitude);
                v_eq.longitude  := to_num(l_raw(i).longitude);
                v_eq.depth_km   := to_num(l_raw(i).depth);
                v_eq.magnitude  := to_num(l_raw(i).mag);

                -- Cleaning rules: the FIRST problem found is the reject reason
                IF v_eq.event_id IS NULL THEN
                    v_reason := 'MISSING_EVENT_ID';
                ELSIF l_raw(i).version_rank > 1 THEN
                    v_reason := 'DUPLICATE: older copy of event ' || v_eq.event_id;
                ELSIF v_eq.event_time IS NULL THEN
                    v_reason := 'BAD_TIME: cannot read "' || l_raw(i).time_str || '"';
                ELSIF v_eq.latitude IS NULL OR v_eq.longitude IS NULL THEN
                    v_reason := 'BAD_COORDINATES: missing or not a number';
                ELSIF v_eq.latitude NOT BETWEEN -90 AND 90
                   OR v_eq.longitude NOT BETWEEN -180 AND 180 THEN
                    v_reason := 'COORDINATES_OUT_OF_RANGE';
                ELSIF v_eq.magnitude IS NULL THEN
                    v_reason := 'BAD_MAGNITUDE: missing or not a number';
                ELSIF v_eq.magnitude NOT BETWEEN -1 AND 10 THEN
                    v_reason := 'MAGNITUDE_OUT_OF_RANGE: ' || v_eq.magnitude;
                ELSIF TRIM(l_raw(i).depth) IS NOT NULL AND v_eq.depth_km IS NULL THEN
                    v_reason := 'BAD_DEPTH: not a number';
                ELSIF v_eq.depth_km NOT BETWEEN -10 AND 800 THEN
                    v_reason := 'DEPTH_OUT_OF_RANGE: ' || v_eq.depth_km;
                ELSIF NVL(LOWER(TRIM(l_raw(i).event_type)), 'unknown') <> 'earthquake' THEN
                    -- Rule R2: only real earthquakes enter the system.
                    -- Blasts, explosions, landslides... are kept here with a reason.
                    v_reason := 'NOT_EARTHQUAKE: ' || l_raw(i).event_type;
                END IF;

                IF v_reason IS NOT NULL THEN
                    add_reject(l_raw(i), v_reason);
                ELSE
                    -- Standardise the remaining columns
                    v_eq.mag_type_code := LOWER(TRIM(l_raw(i).mag_type));
                    v_eq.network_code  := LOWER(TRIM(l_raw(i).net));
                    v_eq.event_type    := NVL(LOWER(TRIM(l_raw(i).event_type)), 'unknown');
                    v_eq.place_text    := SUBSTR(TRIM(l_raw(i).place), 1, 300);
                    v_eq.region_id     := get_region_id(parse_region(l_raw(i).place));
                    v_eq.review_status := CASE LOWER(TRIM(l_raw(i).status))
                                              WHEN 'reviewed' THEN 'reviewed'
                                              ELSE 'automatic'
                                          END;
                    v_eq.nst           := to_num(l_raw(i).nst);
                    v_eq.gap           := to_num(l_raw(i).gap);
                    v_eq.rms           := to_num(l_raw(i).rms);
                    v_eq.usgs_updated  := to_ts(l_raw(i).updated_str);
                    v_eq.load_id       := p_load_id;
                    v_eq.created_at    := SYSTIMESTAMP;
                    -- mag_class_id / depth_class_id are filled by trg_eq_classify

                    l_good(l_good.COUNT + 1)        := v_eq;
                    l_good_raw_ids(l_good.COUNT)    := l_raw(i).raw_id;
                END IF;
            END LOOP;

            -- 3. FORALL: send the whole batch of good rows in one call.
            --    SAVE EXCEPTIONS: if a row breaks a constraint (e.g. the event
            --    was already loaded before), keep going and record it.
            IF l_good.COUNT > 0 THEN
                BEGIN
                    FORALL i IN 1 .. l_good.COUNT SAVE EXCEPTIONS
                        INSERT INTO earthquakes VALUES l_good(i);
                    v_loaded := v_loaded + l_good.COUNT;
                EXCEPTION
                    WHEN e_bulk_errors THEN
                        v_loaded := v_loaded + l_good.COUNT - SQL%BULK_EXCEPTIONS.COUNT;
                        FOR j IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
                            DECLARE
                                v_idx PLS_INTEGER := SQL%BULK_EXCEPTIONS(j).ERROR_INDEX;
                                v_rej eq_rejects%ROWTYPE;
                            BEGIN
                                v_rej.load_id       := p_load_id;
                                v_rej.raw_id        := l_good_raw_ids(v_idx);
                                v_rej.event_id_raw  := l_good(v_idx).event_id;
                                v_rej.reject_reason := SUBSTR('DB_RULE: ' ||
                                    SQLERRM(-SQL%BULK_EXCEPTIONS(j).ERROR_CODE), 1, 400);
                                v_rej.rejected_at   := SYSTIMESTAMP;
                                l_bad(l_bad.COUNT + 1) := v_rej;
                            END;
                        END LOOP;
                END;
            END IF;

            IF l_bad.COUNT > 0 THEN
                FORALL i IN 1 .. l_bad.COUNT
                    INSERT INTO eq_rejects VALUES l_bad(i);
                v_rejected := v_rejected + l_bad.COUNT;
            END IF;

            -- Commit per batch and record progress (you can watch LOAD_RUNS
            -- from a second SQL Developer tab while it runs)
            UPDATE load_runs
            SET    rows_loaded = v_loaded, rows_rejected = v_rejected
            WHERE  load_id = p_load_id;
            COMMIT;
        END LOOP;
        CLOSE c_raw;

        UPDATE load_runs
        SET    status = 'DONE', finished_at = SYSTIMESTAMP
        WHERE  load_id = p_load_id;
        COMMIT;

    EXCEPTION
        WHEN OTHERS THEN
            IF c_raw%ISOPEN THEN
                CLOSE c_raw;
            END IF;
            ROLLBACK;
            -- Only mark FAILED if this run actually started processing;
            -- a refused request (e.g. -20105) must not change a DONE load.
            IF v_started THEN
                UPDATE load_runs
                SET    status = 'FAILED', finished_at = SYSTIMESTAMP
                WHERE  load_id = p_load_id;
                COMMIT;
            END IF;
            RAISE;
    END transform_load;

    -- =================================================================
    -- REPORT: what was loaded and rejected, and do the numbers add up?
    -- =================================================================
    PROCEDURE print_report(p_load_id IN NUMBER) IS
        v_run    load_runs%ROWTYPE;
    BEGIN
        SELECT * INTO v_run FROM load_runs WHERE load_id = p_load_id;

        DBMS_OUTPUT.PUT_LINE(RPAD('=', 60, '='));
        DBMS_OUTPUT.PUT_LINE('  DATA LOAD REPORT   load #' || v_run.load_id);
        DBMS_OUTPUT.PUT_LINE(RPAD('=', 60, '='));
        DBMS_OUTPUT.PUT_LINE(RPAD('File:', 25)          || v_run.source_file);
        DBMS_OUTPUT.PUT_LINE(RPAD('Status:', 25)        || v_run.status);
        DBMS_OUTPUT.PUT_LINE(RPAD('Started:', 25)       || TO_CHAR(v_run.started_at,  'YYYY-MM-DD HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE(RPAD('Finished:', 25)      || TO_CHAR(v_run.finished_at, 'YYYY-MM-DD HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 60, '-'));
        DBMS_OUTPUT.PUT_LINE(RPAD('Rows read:', 25)     || LPAD(TO_CHAR(v_run.rows_read,     '999,999,990'), 14));
        DBMS_OUTPUT.PUT_LINE(RPAD('Rows loaded:', 25)   || LPAD(TO_CHAR(v_run.rows_loaded,   '999,999,990'), 14));
        DBMS_OUTPUT.PUT_LINE(RPAD('Rows rejected:', 25) || LPAD(TO_CHAR(v_run.rows_rejected, '999,999,990'), 14));

        IF v_run.rows_read = v_run.rows_loaded + v_run.rows_rejected THEN
            DBMS_OUTPUT.PUT_LINE('CHECK OK: every row read is either loaded or rejected.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('CHECK FAILED: ' ||
                (v_run.rows_read - v_run.rows_loaded - v_run.rows_rejected) ||
                ' rows are unaccounted for.');
        END IF;

        DBMS_OUTPUT.PUT_LINE(RPAD('-', 60, '-'));
        DBMS_OUTPUT.PUT_LINE('Rejected rows by reason:');
        FOR r IN (
            SELECT REGEXP_SUBSTR(reject_reason, '^[A-Z_]+') AS reason_code,
                   COUNT(*) AS cnt
            FROM   eq_rejects
            WHERE  load_id = p_load_id
            GROUP  BY REGEXP_SUBSTR(reject_reason, '^[A-Z_]+')
            ORDER  BY cnt DESC
        ) LOOP
            DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.reason_code, 30) ||
                                 LPAD(TO_CHAR(r.cnt, '999,999,990'), 14));
        END LOOP;
        DBMS_OUTPUT.PUT_LINE(RPAD('=', 60, '='));

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20104, 'Load run #' || p_load_id || ' does not exist.');
    END print_report;

    -- =================================================================
    -- One call does the whole pipeline for a file
    -- =================================================================
    PROCEDURE run_full_load(p_file_name IN VARCHAR2) IS
        v_load_id NUMBER;
    BEGIN
        v_load_id := extract_file(p_file_name);
        transform_load(v_load_id);
        print_report(v_load_id);
    END run_full_load;

END pkg_etl;
/
