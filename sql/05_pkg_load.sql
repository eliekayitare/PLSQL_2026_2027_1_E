-- =====================================================================
-- 05_pkg_load.sql        
-- TRANSFORM + LOAD, written in PL/SQL.  
--   Transform = check every staging row, then FIX / FLAG / REJECT with a reason
--   Load      = good rows -> air_readings, bad rows -> load_rejects, and a report is printed
-- =====================================================================

CREATE OR REPLACE FUNCTION f_to_number (p_text IN VARCHAR2) RETURN NUMBER DETERMINISTIC IS
BEGIN
  RETURN TO_NUMBER(TRIM(p_text), '99999999990.999999999999999', 'NLS_NUMERIC_CHARACTERS=''.,''');
EXCEPTION
  WHEN OTHERS THEN
    RETURN NULL;     
END f_to_number;
/

CREATE OR REPLACE FUNCTION f_to_timestamp (p_text IN VARCHAR2) RETURN TIMESTAMP DETERMINISTIC IS
BEGIN
  RETURN TO_TIMESTAMP(TRIM(p_text), 'YYYY-MM-DD"T"HH24:MI:SS"Z"');
EXCEPTION
  WHEN OTHERS THEN
    RETURN NULL;
END f_to_timestamp;
/

CREATE OR REPLACE PACKAGE pkg_load AS
  PROCEDURE run_load   (p_user_id IN NUMBER);  
  PROCEDURE reset_data (p_user_id IN NUMBER);  
END pkg_load;
/

CREATE OR REPLACE PACKAGE BODY pkg_load AS

  PROCEDURE run_load (p_user_id IN NUMBER) IS

   
    CURSOR c_stg IS
    SELECT file_row, device, datetime_utc, lat, lon, pm25, speed, tile_id
    FROM stg_air_raw;

    TYPE t_stg_rows IS TABLE OF c_stg%ROWTYPE;
    v_rows t_stg_rows;                    

    TYPE t_num IS TABLE OF NUMBER       INDEX BY PLS_INTEGER;
    TYPE t_ts  IS TABLE OF TIMESTAMP    INDEX BY PLS_INTEGER;
    TYPE t_txt IS TABLE OF VARCHAR2(60) INDEX BY PLS_INTEGER;
    TYPE t_map IS TABLE OF NUMBER       INDEX BY VARCHAR2(60);

    -- GOOD rows of one batch. Position 5 of every list is the SAME row.
    g_src t_num;  g_file t_num;  g_sensor t_num;  g_area t_num;  g_lat t_num;  g_lon t_num;
    g_pm25 t_num; g_speed t_num; g_utc t_ts;      g_local t_ts;  g_flag t_txt;
    g_n PLS_INTEGER := 0;

    -- REJECTED rows of one batch (raw text kept as received)
    r_file t_num;   r_reason t_txt; r_device t_txt; r_dt t_txt; r_lat t_txt;
    r_lon t_txt;    r_pm25 t_txt;   r_speed t_txt;  r_tile t_txt;
    r_n PLS_INTEGER := 0;

    v_sensors   t_map;                     
    v_reason    VARCHAR2(30);
    v_lat NUMBER; v_lon NUMBER; v_pm25 NUMBER; v_speed NUMBER; v_tile NUMBER;
    v_utc       TIMESTAMP;

    v_run_id   NUMBER;
    v_read     NUMBER := 0;
    v_loaded   NUMBER := 0;
    v_rejected  NUMBER := 0;
    v_flagged   NUMBER := 0;
    v_stg_count NUMBER := 0;
    v_t0     NUMBER;
    v_msg   VARCHAR2(400);

    e_dml_errors EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_dml_errors, -24381);   

    -- small helper: put row number p_i of the batch into the rejected lists
    PROCEDURE add_reject (p_i IN PLS_INTEGER, p_reason IN VARCHAR2) IS
    BEGIN
      r_n := r_n + 1;
      r_file(r_n)   := v_rows(p_i).file_row;
      r_reason(r_n) := p_reason;
      r_device(r_n) := v_rows(p_i).device;
      r_dt(r_n)   := v_rows(p_i).datetime_utc;
      r_lat(r_n) := v_rows(p_i).lat;
      r_lon(r_n)  := v_rows(p_i).lon;
      r_pm25(r_n)   := v_rows(p_i).pm25;
      r_speed(r_n) := v_rows(p_i).speed;
      r_tile(r_n)   := v_rows(p_i).tile_id;
    END add_reject;

  BEGIN
  
    pkg_security.check_access(p_user_id, 'RUN_LOAD');

    v_t0 := DBMS_UTILITY.GET_TIME;
    INSERT INTO load_runs (started_by, source_name, status)
    VALUES (p_user_id, 'stg_air_raw', 'RUNNING')
    RETURNING run_id INTO v_run_id;
    COMMIT;      -- the run record must survive even if the load fails later
    DBMS_OUTPUT.PUT_LINE('Load run ' || v_run_id || ' started ' || TO_CHAR(SYSDATE, 'DD-MON-YYYY HH24:MI:SS'));

    
    --    MERGE = insert only what is new, so running again adds nothing (safe to repeat).
    MERGE INTO sensors s
    USING (SELECT DISTINCT TRIM(device) AS device_code
             FROM stg_air_raw
            WHERE TRIM(device) IS NOT NULL) e
       ON (s.device_code = e.device_code)
     WHEN NOT MATCHED THEN
       INSERT (device_code) VALUES (e.device_code);

    MERGE INTO grid_areas a
    USING (SELECT f_to_number(tile_id)  AS tile,
     ROUND(AVG(f_to_number(lat)), 6)  AS lat,
   ROUND(AVG(f_to_number(lon)), 6)   AS lon
   FROM stg_air_raw
  WHERE f_to_number(tile_id) IS NOT NULL
  AND f_to_number(lat)  IS NOT NULL
  AND f_to_number(lon)  IS NOT NULL
  GROUP BY f_to_number(tile_id)) s
       ON (a.area_id = s.tile)
     WHEN NOT MATCHED THEN
       INSERT (area_id, center_lat, center_lon) VALUES (s.tile, s.lat, s.lon);

    FOR s IN (SELECT sensor_id, device_code FROM sensors) LOOP
      v_sensors(s.device_code) := s.sensor_id;
    END LOOP;

    OPEN c_stg;
    LOOP
      FETCH c_stg BULK COLLECT INTO v_rows LIMIT pkg_rules.c_batch_size;
      EXIT WHEN v_rows.COUNT = 0;
      g_n := 0;
      r_n := 0;

      FOR i IN 1 .. v_rows.COUNT LOOP
        v_reason := NULL;
        v_lat   := f_to_number(v_rows(i).lat);
        v_lon   := f_to_number(v_rows(i).lon);
        v_pm25  := f_to_number(v_rows(i).pm25);
        v_speed := f_to_number(v_rows(i).speed);
        v_tile  := f_to_number(v_rows(i).tile_id);
        v_utc   := f_to_timestamp(v_rows(i).datetime_utc);

        -- the first rule that fails gives the reason
        IF    TRIM(v_rows(i).device)       IS NULL THEN v_reason := 'MISSING_DEVICE';
        ELSIF TRIM(v_rows(i).datetime_utc) IS NULL THEN v_reason := 'MISSING_TIME';
        ELSIF TRIM(v_rows(i).lat) IS NULL OR TRIM(v_rows(i).lon) IS NULL THEN v_reason := 'MISSING_LOCATION';
        ELSIF TRIM(v_rows(i).pm25)         IS NULL THEN v_reason := 'MISSING_PM25';
        ELSIF TRIM(v_rows(i).tile_id)      IS NULL THEN v_reason := 'MISSING_TILE';
        ELSIF v_utc IS NULL                         THEN v_reason := 'BAD_TIMESTAMP';
        ELSIF v_lat IS NULL OR v_lon IS NULL OR v_pm25 IS NULL OR v_tile IS NULL THEN v_reason := 'BAD_NUMBER';
        ELSIF TRIM(v_rows(i).speed) IS NOT NULL AND v_speed IS NULL THEN v_reason := 'BAD_NUMBER';
        ELSIF v_lat NOT BETWEEN pkg_rules.c_lat_min AND pkg_rules.c_lat_max
           OR v_lon NOT BETWEEN pkg_rules.c_lon_min AND pkg_rules.c_lon_max THEN v_reason := 'OUT_OF_KIGALI';
        ELSIF v_pm25 <= pkg_rules.c_min_pm25        THEN v_reason := 'PM25_TOO_LOW';
        ELSIF v_pm25 >  pkg_rules.c_max_pm25        THEN v_reason := 'PM25_TOO_HIGH';
        ELSIF v_speed < pkg_rules.c_min_speed OR v_speed > pkg_rules.c_max_speed THEN v_reason := 'BAD_SPEED';
        END IF;

        IF v_reason IS NOT NULL THEN
          add_reject(i, v_reason);                                  
        ELSE
  g_n := g_n + 1;
   g_src(g_n) := i;                                       
  g_file(g_n) := v_rows(i).file_row;
  g_sensor(g_n) := v_sensors(TRIM(v_rows(i).device));
  g_area(g_n)   := v_tile;
  g_utc(g_n)    := v_utc;
  g_local(g_n)  := v_utc + NUMTODSINTERVAL(pkg_rules.c_tz_offset_hrs, 'HOUR');  
 g_lat(g_n)    := v_lat;
g_lon(g_n)    := v_lon;
  g_pm25(g_n)   := v_pm25;
  g_speed(g_n)  := v_speed;
    IF v_pm25 > pkg_rules.c_flag_pm25 THEN                     
     g_flag(g_n) := 'FLAGGED';
  ELSE
   g_flag(g_n) := 'OK';
          END IF;
        END IF;
      END LOOP;

     
      IF g_n > 0 THEN
      BEGIN
      FORALL i IN 1 .. g_n SAVE EXCEPTIONS
        INSERT INTO air_readings
      (run_id, sensor_id, area_id, file_row, reading_time_utc, reading_time_local,
      latitude, longitude, pm25, speed, quality_flag)
            VALUES (v_run_id, g_sensor(i), g_area(i), g_file(i), g_utc(i), g_local(i),
                    g_lat(i), g_lon(i), g_pm25(i), g_speed(i), g_flag(i));
          v_loaded := v_loaded + g_n;
        EXCEPTION
          WHEN e_dml_errors THEN
            
            v_loaded := v_loaded + g_n - SQL%BULK_EXCEPTIONS.COUNT;
            FOR k IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
              IF SQL%BULK_EXCEPTIONS(k).ERROR_CODE = 1 THEN          -- ORA-00001 = unique rule broken
                add_reject(g_src(SQL%BULK_EXCEPTIONS(k).ERROR_INDEX), 'DUPLICATE_ROW');
              ELSE
                add_reject(g_src(SQL%BULK_EXCEPTIONS(k).ERROR_INDEX), 'DATABASE_ERROR');
              END IF;
            END LOOP;
        END;
      END IF;

     
      IF r_n > 0 THEN
        FORALL i IN 1 .. r_n
          INSERT INTO load_rejects
                 (run_id, file_row, reason_code, raw_device, raw_datetime, raw_lat, raw_lon, raw_pm25, raw_speed, raw_tile_id)
          VALUES (v_run_id, r_file(i), r_reason(i), r_device(i), r_dt(i), r_lat(i), r_lon(i), r_pm25(i), r_speed(i), r_tile(i));
      END IF;

      v_read     := v_read + v_rows.COUNT;
      v_rejected := v_rejected + r_n;
    END LOOP;
    CLOSE c_stg;

    SELECT COUNT(*) INTO v_stg_count FROM stg_air_raw;
    SELECT COUNT(*) INTO v_flagged
      FROM air_readings WHERE run_id = v_run_id AND quality_flag = 'FLAGGED';

    IF v_read <> v_loaded + v_rejected OR v_read <> v_stg_count THEN
      RAISE_APPLICATION_ERROR(-20010, 'Counts do not match: staging ' || v_stg_count ||
                              ', read ' || v_read || ', loaded ' || v_loaded || ', rejected ' || v_rejected);
    END IF;

    UPDATE load_runs
       SET finished_at = SYSTIMESTAMP, rows_read = v_read, rows_loaded = v_loaded,
           rows_rejected = v_rejected, rows_flagged = v_flagged, status = 'SUCCESS'
     WHERE run_id = v_run_id;
    COMMIT;      -- ONE commit, only after everything passed (all or nothing)

    --  The load report
    DBMS_OUTPUT.PUT_LINE('Rows read from staging ............ ' || TO_CHAR(v_read,     'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Rows loaded into AIR_READINGS ..... ' || TO_CHAR(v_loaded,   'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('   of which FLAGGED (PM2.5 > ' || pkg_rules.c_flag_pm25 || ') ... ' || TO_CHAR(v_flagged, 'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Rows rejected ..................... ' || TO_CHAR(v_rejected, 'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Rejected by reason:');
    FOR r IN (SELECT reason_code, COUNT(*) AS n
                FROM load_rejects
               WHERE run_id = v_run_id
               GROUP BY reason_code
               ORDER BY n DESC) LOOP
      DBMS_OUTPUT.PUT_LINE('   ' || RPAD(r.reason_code, 20, '.') || ' ' || TO_CHAR(r.n, 'FM999,999,990'));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Check: staging = loaded + rejected ... OK');
    DBMS_OUTPUT.PUT_LINE('Load finished in ' || ROUND((DBMS_UTILITY.GET_TIME - v_t0) / 100, 1) ||
                         ' s (BULK COLLECT LIMIT ' || pkg_rules.c_batch_size || ', FORALL)');

  EXCEPTION
    WHEN OTHERS THEN
      v_msg := SUBSTR(SQLERRM, 1, 400);
      ROLLBACK;                               
      IF c_stg%ISOPEN THEN
        CLOSE c_stg;
      END IF;
      IF v_run_id IS NOT NULL THEN
        UPDATE load_runs
           SET status = 'FAILED', finished_at = SYSTIMESTAMP, message = v_msg
         WHERE run_id = v_run_id;
        COMMIT;
      END IF;
      RAISE;                                    
  END run_load;


  PROCEDURE reset_data (p_user_id IN NUMBER) IS
  BEGIN
    pkg_security.check_access(p_user_id, 'RESET_DATA');
    DELETE FROM air_readings;
    DELETE FROM load_rejects;
    DELETE FROM load_runs;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Readings, rejects and load runs were cleared (sensors and areas are kept).');
  END reset_data;

END pkg_load;
/


