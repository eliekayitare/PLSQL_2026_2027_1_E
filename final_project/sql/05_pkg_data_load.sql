-- ===========================================
-- SCRIPT  : 05_pkg_data_load.sql
-- Phase   : 3 - load and clean the real data
-- Objects : v_stg_trips_typed, v_station_capacity, pkg_data_load
-- Rules   : R5 (ride must end after it starts) + cleaning rules C1 to C7
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
SET SERVEROUTPUT ON
SET TIMING ON

-- typed view: converts the raw text once; a bad value becomes NULL, not an error
CREATE OR REPLACE VIEW v_stg_trips_typed AS
SELECT s.stg_row_id,
       s.ride_id,
       s.rideable_type,
       s.started_at,
       s.ended_at,
       s.start_station_name,
       s.start_station_id,
       s.end_station_name,
       s.end_station_id,
       s.start_lat,
       s.start_lng,
       s.end_lat,
       s.end_lng,
       s.member_casual,
       TO_TIMESTAMP(s.started_at DEFAULT NULL ON CONVERSION ERROR, 'YYYY-MM-DD HH24:MI:SS.FF3') AS ts_start,
       TO_TIMESTAMP(s.ended_at   DEFAULT NULL ON CONVERSION ERROR, 'YYYY-MM-DD HH24:MI:SS.FF3') AS ts_end,
       TO_NUMBER(s.start_lat DEFAULT NULL ON CONVERSION ERROR) AS n_start_lat,
       TO_NUMBER(s.start_lng DEFAULT NULL ON CONVERSION ERROR) AS n_start_lng,
       TO_NUMBER(s.end_lat   DEFAULT NULL ON CONVERSION ERROR) AS n_end_lat,
       TO_NUMBER(s.end_lng   DEFAULT NULL ON CONVERSION ERROR) AS n_end_lng
FROM   stg_trips s;

CREATE OR REPLACE VIEW v_station_capacity AS
SELECT TRIM(short_name)                                     AS station_id,
       TRIM(station_name)                                   AS station_name,
       TO_NUMBER(lat      DEFAULT NULL ON CONVERSION ERROR) AS latitude,
       TO_NUMBER(lon      DEFAULT NULL ON CONVERSION ERROR) AS longitude,
       TO_NUMBER(capacity DEFAULT NULL ON CONVERSION ERROR) AS capacity
FROM   ext_station_capacity
WHERE  short_name IS NOT NULL;

-- ===========================================
-- PACKAGE : pkg_data_load
-- Phase   : 3 - load and clean
-- Rules   : R5, C1 to C7 (see reject_reason)
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
CREATE OR REPLACE PACKAGE pkg_data_load AS
    -- cleaning limits in one place, so a rule can be changed live
    c_file_name   CONSTANT VARCHAR2(100) := '202609-capitalbikeshare-tripdata.csv';
    c_batch_size  CONSTANT PLS_INTEGER   := 10000;
    c_min_minutes CONSTANT NUMBER        := 1;      -- C6: shorter = false start
    c_max_minutes CONSTANT NUMBER        := 1440;   -- C5: longer than 24 h = lost bike
    c_period_from CONSTANT DATE          := DATE '2026-09-01';
    c_period_to   CONSTANT DATE          := DATE '2026-10-01';

    FUNCTION  duration_minutes(p_start IN TIMESTAMP, p_end IN TIMESTAMP) RETURN NUMBER;
    PROCEDURE load_stations;
    PROCEDURE load_trips(p_load_id IN NUMBER);
    PROCEDURE print_load_report(p_load_id IN NUMBER DEFAULT NULL);
    PROCEDURE run_full_load;
END pkg_data_load;
/

CREATE OR REPLACE PACKAGE BODY pkg_data_load AS

    -- reads the staging rows in stg_row_id order
    CURSOR c_stage IS
        SELECT *
        FROM   v_stg_trips_typed
        ORDER  BY stg_row_id;

    TYPE t_stage_tab  IS TABLE OF c_stage%ROWTYPE       INDEX BY PLS_INTEGER;
    TYPE t_trip_tab   IS TABLE OF trips%ROWTYPE         INDEX BY PLS_INTEGER;
    TYPE t_reject_tab IS TABLE OF rejected_rows%ROWTYPE INDEX BY PLS_INTEGER;
    TYPE t_index_tab  IS TABLE OF PLS_INTEGER           INDEX BY PLS_INTEGER;
    TYPE t_type_map   IS TABLE OF bike_types.bike_type_id%TYPE INDEX BY VARCHAR2(20);

    -- private: bike type code -> id, filled once from BIKE_TYPES
    g_types t_type_map;

    -- custom exception: raised by FORALL ... SAVE EXCEPTIONS when some rows fail
    e_bulk_errors EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_bulk_errors, -24381);

    FUNCTION duration_minutes(p_start IN TIMESTAMP, p_end IN TIMESTAMP) RETURN NUMBER IS
        v_gap INTERVAL DAY(9) TO SECOND(3);
    BEGIN
        IF p_start IS NULL OR p_end IS NULL THEN
            RETURN NULL;
        END IF;
        v_gap := p_end - p_start;
        RETURN EXTRACT(DAY    FROM v_gap) * 1440
             + EXTRACT(HOUR   FROM v_gap) * 60
             + EXTRACT(MINUTE FROM v_gap)
             + EXTRACT(SECOND FROM v_gap) / 60;
    END duration_minutes;

    -- private: returns NULL for a good row, otherwise the reason it is rejected.
    -- the order of the checks decides the reason when a row has several problems.
    FUNCTION reject_reason(p IN c_stage%ROWTYPE) RETURN VARCHAR2 IS
        v_minutes NUMBER;
    BEGIN
        IF p.ride_id IS NULL THEN
            RETURN 'C1: missing ride ID';
        END IF;

        IF p.ts_start IS NULL OR p.ts_end IS NULL THEN
            RETURN 'C2: invalid timestamp format';
        END IF;

        IF p.ts_end <= p.ts_start THEN
            RETURN 'R5: ride ends before or when it starts';
        END IF;

        IF p.ts_start < c_period_from OR p.ts_start >= c_period_to THEN
            RETURN 'C3: started outside the study period (September 2026)';
        END IF;

        IF p.end_station_id IS NULL AND (p.n_end_lat IS NULL OR p.n_end_lng IS NULL) THEN
            RETURN 'C4: no end location (bike not returned)';
        END IF;

        v_minutes := duration_minutes(p.ts_start, p.ts_end);

        IF v_minutes > c_max_minutes THEN
            RETURN 'C5: longer than ' || c_max_minutes || ' minutes (bike lost or not returned)';
        END IF;

        IF v_minutes < c_min_minutes THEN
            RETURN 'C6: shorter than ' || c_min_minutes || ' minute(s) (false start)';
        END IF;

        IF NOT g_types.EXISTS(NVL(p.rideable_type, '?'))
           OR NVL(p.member_casual, '?') NOT IN ('member', 'casual') THEN
            RETURN 'C7: unknown bike type or rider type';
        END IF;

        RETURN NULL;
    END reject_reason;

    PROCEDURE load_stations IS
    BEGIN
        MERGE INTO stations st
        USING (SELECT station_id, station_name, latitude, longitude, capacity
               FROM   v_station_capacity
               WHERE  capacity > 0) src
        ON (st.station_id = src.station_id)
        WHEN MATCHED THEN
            UPDATE SET st.station_name = src.station_name,
                       st.latitude     = src.latitude,
                       st.longitude    = src.longitude,
                       st.capacity     = src.capacity
        WHEN NOT MATCHED THEN
            INSERT (station_id, station_name, latitude, longitude, capacity)
            VALUES (src.station_id, src.station_name, src.latitude, src.longitude, src.capacity);

        DBMS_OUTPUT.PUT_LINE('Stations merged : ' || SQL%ROWCOUNT);
        COMMIT;
    END load_stations;

    PROCEDURE load_trips(p_load_id IN NUMBER) IS
        v_stage    t_stage_tab;
        v_good     t_trip_tab;
        v_source   t_index_tab;      -- v_source(n) = position in v_stage of good row n
        v_reject   t_reject_tab;
        v_reason   VARCHAR2(200);
        v_n        PLS_INTEGER;
        v_read     PLS_INTEGER := 0;
        v_loaded   PLS_INTEGER := 0;
        v_rejected PLS_INTEGER := 0;

        -- copies the raw text of one staging row into the reject list
        PROCEDURE add_reject(p_i IN PLS_INTEGER, p_reason IN VARCHAR2) IS
            v_k PLS_INTEGER := v_reject.COUNT + 1;
        BEGIN
            v_reject(v_k).load_id            := p_load_id;
            v_reject(v_k).ride_id            := v_stage(p_i).ride_id;
            v_reject(v_k).rideable_type      := v_stage(p_i).rideable_type;
            v_reject(v_k).started_at         := v_stage(p_i).started_at;
            v_reject(v_k).ended_at           := v_stage(p_i).ended_at;
            v_reject(v_k).start_station_name := v_stage(p_i).start_station_name;
            v_reject(v_k).start_station_id   := v_stage(p_i).start_station_id;
            v_reject(v_k).end_station_name   := v_stage(p_i).end_station_name;
            v_reject(v_k).end_station_id     := v_stage(p_i).end_station_id;
            v_reject(v_k).start_lat          := v_stage(p_i).start_lat;
            v_reject(v_k).start_lng          := v_stage(p_i).start_lng;
            v_reject(v_k).end_lat            := v_stage(p_i).end_lat;
            v_reject(v_k).end_lng            := v_stage(p_i).end_lng;
            v_reject(v_k).member_casual      := v_stage(p_i).member_casual;
            v_reject(v_k).reason             := SUBSTR(p_reason, 1, 200);
        END add_reject;
    BEGIN
        g_types.DELETE;
        FOR r IN (SELECT type_code, bike_type_id FROM bike_types) LOOP
            g_types(r.type_code) := r.bike_type_id;
        END LOOP;

        OPEN c_stage;
        LOOP
            -- 1. read up to 10 000 rows in one trip to the SQL engine
            FETCH c_stage BULK COLLECT INTO v_stage LIMIT c_batch_size;
            EXIT WHEN v_stage.COUNT = 0;

            v_good.DELETE;
            v_source.DELETE;
            v_reject.DELETE;

            -- 2. check every row in memory and split good from bad
            FOR i IN 1 .. v_stage.COUNT LOOP
                v_reason := reject_reason(v_stage(i));

                IF v_reason IS NULL THEN
                    v_n := v_good.COUNT + 1;
                    v_good(v_n).ride_id          := v_stage(i).ride_id;
                    v_good(v_n).bike_type_id     := g_types(v_stage(i).rideable_type);
                    v_good(v_n).started_at       := v_stage(i).ts_start;
                    v_good(v_n).ended_at         := v_stage(i).ts_end;
                    v_good(v_n).duration_min     := ROUND(duration_minutes(v_stage(i).ts_start,
                                                                           v_stage(i).ts_end), 2);
                    v_good(v_n).start_station_id := TRIM(v_stage(i).start_station_id);   -- C fix
                    v_good(v_n).end_station_id   := TRIM(v_stage(i).end_station_id);
                    v_good(v_n).start_lat        := v_stage(i).n_start_lat;
                    v_good(v_n).start_lng        := v_stage(i).n_start_lng;
                    v_good(v_n).end_lat          := v_stage(i).n_end_lat;
                    v_good(v_n).end_lng          := v_stage(i).n_end_lng;
                    v_good(v_n).rider_type       := v_stage(i).member_casual;
                    v_good(v_n).load_id          := p_load_id;
                    v_source(v_n)                := i;
                ELSE
                    add_reject(i, v_reason);
                END IF;
            END LOOP;

            -- 3. write all good rows in one trip; a row the database refuses
            --    (duplicate key, unknown station...) is caught, not fatal
            BEGIN
                FORALL i IN 1 .. v_good.COUNT SAVE EXCEPTIONS
                    INSERT INTO trips VALUES v_good(i);
                v_loaded := v_loaded + v_good.COUNT;
            EXCEPTION
                WHEN e_bulk_errors THEN
                    v_loaded := v_loaded + v_good.COUNT - SQL%BULK_EXCEPTIONS.COUNT;
                    FOR j IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
                        add_reject(v_source(SQL%BULK_EXCEPTIONS(j).ERROR_INDEX),
                                   'DB: ' || SQLERRM(-SQL%BULK_EXCEPTIONS(j).ERROR_CODE));
                    END LOOP;
            END;

            -- 4. bad rows are never lost: saved with their raw values and reason
            FORALL i IN 1 .. v_reject.COUNT
                INSERT INTO rejected_rows
                    (load_id, ride_id, rideable_type, started_at, ended_at,
                     start_station_name, start_station_id, end_station_name, end_station_id,
                     start_lat, start_lng, end_lat, end_lng, member_casual, reason)
                VALUES
                    (v_reject(i).load_id, v_reject(i).ride_id, v_reject(i).rideable_type,
                     v_reject(i).started_at, v_reject(i).ended_at,
                     v_reject(i).start_station_name, v_reject(i).start_station_id,
                     v_reject(i).end_station_name, v_reject(i).end_station_id,
                     v_reject(i).start_lat, v_reject(i).start_lng,
                     v_reject(i).end_lat, v_reject(i).end_lng,
                     v_reject(i).member_casual, v_reject(i).reason);

            v_read     := v_read + v_stage.COUNT;
            v_rejected := v_rejected + v_reject.COUNT;
        END LOOP;
        CLOSE c_stage;

        UPDATE load_runs
        SET    rows_read     = v_read,
               rows_loaded   = v_loaded,
               rows_rejected = v_rejected,
               finished_at   = SYSTIMESTAMP
        WHERE  load_id = p_load_id;

        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            IF c_stage%ISOPEN THEN
                CLOSE c_stage;
            END IF;
            ROLLBACK;
            RAISE;
    END load_trips;

    PROCEDURE print_load_report(p_load_id IN NUMBER DEFAULT NULL) IS
        CURSOR c_reasons(p_id NUMBER) IS
            SELECT reason, COUNT(*) AS how_many
            FROM   rejected_rows
            WHERE  load_id = p_id
            GROUP  BY reason
            ORDER  BY how_many DESC;

        v_id  load_runs.load_id%TYPE;
        r_run load_runs%ROWTYPE;
    BEGIN
        IF p_load_id IS NULL THEN
            SELECT MAX(load_id) INTO v_id FROM load_runs;
        ELSE
            v_id := p_load_id;
        END IF;

        SELECT * INTO r_run FROM load_runs WHERE load_id = v_id;

        DBMS_OUTPUT.PUT_LINE('==========================================');
        DBMS_OUTPUT.PUT_LINE(' BIKEFLOW LOAD REPORT - load ' || r_run.load_id);
        DBMS_OUTPUT.PUT_LINE('==========================================');
        DBMS_OUTPUT.PUT_LINE('File      : ' || r_run.file_name);
        DBMS_OUTPUT.PUT_LINE('Loaded by : ' || r_run.loaded_by);
        DBMS_OUTPUT.PUT_LINE('Started   : ' || TO_CHAR(r_run.started_at,  'YYYY-MM-DD HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('Finished  : ' || TO_CHAR(r_run.finished_at, 'YYYY-MM-DD HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Rows read     : ' || TO_CHAR(r_run.rows_read,     '999,999'));
        DBMS_OUTPUT.PUT_LINE('Rows loaded   : ' || TO_CHAR(r_run.rows_loaded,   '999,999') ||
            '  (' || ROUND(r_run.rows_loaded   * 100 / NULLIF(r_run.rows_read, 0), 2) || '%)');
        DBMS_OUTPUT.PUT_LINE('Rows rejected : ' || TO_CHAR(r_run.rows_rejected, '999,999') ||
            '  (' || ROUND(r_run.rows_rejected * 100 / NULLIF(r_run.rows_read, 0), 2) || '%)');
        DBMS_OUTPUT.PUT_LINE('------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Rejected rows by reason:');

        FOR r IN c_reasons(v_id) LOOP
            DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.reason, 62) || TO_CHAR(r.how_many, '999,999'));
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('------------------------------------------');
        IF r_run.rows_read = r_run.rows_loaded + r_run.rows_rejected THEN
            DBMS_OUTPUT.PUT_LINE('Check: read = loaded + rejected -> PASS (no row lost)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Check: read = loaded + rejected -> FAIL');
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('No load found.');
    END print_load_report;

    PROCEDURE run_full_load IS
        v_load_id load_runs.load_id%TYPE;
    BEGIN
        -- re-runnable: start from empty clean tables (staging is never touched)
        EXECUTE IMMEDIATE 'TRUNCATE TABLE rejected_rows';
        EXECUTE IMMEDIATE 'TRUNCATE TABLE trips';

        load_stations;

        INSERT INTO load_runs (file_name)
        VALUES (c_file_name)
        RETURNING load_id INTO v_load_id;

        load_trips(v_load_id);
        print_load_report(v_load_id);
    END run_full_load;

END pkg_data_load;
/

-- compile check: must return no rows
SELECT name, type, line, position, text
FROM   user_errors
WHERE  name = 'PKG_DATA_LOAD'
ORDER  BY type, sequence;

-- run the full load
BEGIN
    pkg_data_load.run_full_load;
END;
/

-- quick checks
SELECT COUNT(*) AS stations FROM stations;
SELECT COUNT(*) AS trips    FROM trips;
SELECT COUNT(*) AS rejected FROM rejected_rows;