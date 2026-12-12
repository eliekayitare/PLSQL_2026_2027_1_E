-- 07b_pkg_loader.sql (corrected)

CREATE OR REPLACE PACKAGE pkg_loader AS
  c_min_lat     CONSTANT NUMBER := -2.84;
  c_max_lat     CONSTANT NUMBER := -1.05;
  c_min_lon     CONSTANT NUMBER := 28.86;
  c_max_lon     CONSTANT NUMBER := 30.90;
  c_min_year    CONSTANT NUMBER := 1800;
  c_large_count CONSTANT NUMBER := 1000;
  c_batch_size  CONSTANT PLS_INTEGER := 5000;

  PROCEDURE run_load;
  PROCEDURE reset_load;
  PROCEDURE print_report (p_load_run_id NUMBER DEFAULT NULL);
END pkg_loader;
/

CREATE OR REPLACE PACKAGE BODY pkg_loader AS

  e_bulk_errors EXCEPTION;
  PRAGMA EXCEPTION_INIT (e_bulk_errors, -24381);

  CURSOR c_stg IS
    SELECT x.*,
           (SELECT MIN(p.park_id) FROM parks p
             WHERE x.lat BETWEEN p.min_latitude  AND p.max_latitude
               AND x.lon BETWEEN p.min_longitude AND p.max_longitude) AS park_id
    FROM (
      SELECT s.stg_row_id,
             s.gbif_id AS gbif_text,
             TO_NUMBER(s.gbif_id DEFAULT NULL ON CONVERSION ERROR) AS gbif_num,
             sp.species_id,
             d.dataset_id,
             TO_NUMBER(s.decimal_latitude  DEFAULT NULL ON CONVERSION ERROR) AS lat,
             TO_NUMBER(s.decimal_longitude DEFAULT NULL ON CONVERSION ERROR) AS lon,
             s.event_date,
             TO_NUMBER(s.event_day   DEFAULT NULL ON CONVERSION ERROR) AS ev_day,
             TO_NUMBER(s.event_month DEFAULT NULL ON CONVERSION ERROR) AS ev_month,
             TO_NUMBER(s.event_year  DEFAULT NULL ON CONVERSION ERROR) AS ev_year,
             s.locality,
             s.state_province,
             TO_NUMBER(s.individual_count DEFAULT NULL ON CONVERSION ERROR) AS cnt,
             s.basis_of_record,
             s.recorded_by,
             s.license,
             ROW_NUMBER() OVER (
               PARTITION BY s.species, s.decimal_latitude, s.decimal_longitude,
                            s.event_date, s.recorded_by, s.dataset_key,
                            s.catalog_number, s.individual_count
               ORDER BY TO_NUMBER(s.gbif_id DEFAULT 0 ON CONVERSION ERROR), s.stg_row_id
             ) AS dup_rank
      FROM   stg_gbif_raw s
      LEFT JOIN species  sp ON sp.species_name = s.species
      LEFT JOIN datasets d  ON d.dataset_key   = s.dataset_key
    ) x
    ORDER BY x.stg_row_id;

  TYPE t_stg_tab IS TABLE OF c_stg%ROWTYPE;

  TYPE t_good IS RECORD (
    stg_row_id   NUMBER,
    gbif_num     NUMBER,
    species_id   NUMBER,
    dataset_id   NUMBER,
    park_id      NUMBER,
    event_date   DATE,
    event_end    DATE,
    date_prec    VARCHAR2(10),
    lat          NUMBER,
    lon          NUMBER,
    locality     VARCHAR2(4000),
    province     VARCHAR2(100),
    cnt          NUMBER,
    cnt_flag     VARCHAR2(15),
    basis        VARCHAR2(30),
    recorded_by  VARCHAR2(4000),
    license      VARCHAR2(100)
  );
  TYPE t_good_tab IS TABLE OF t_good INDEX BY PLS_INTEGER;

  TYPE t_rej IS RECORD (
    stg_row_id   NUMBER,
    gbif_text    VARCHAR2(30),
    reason_code  VARCHAR2(30)
  );
  TYPE t_rej_tab IS TABLE OF t_rej INDEX BY PLS_INTEGER;

  g_good t_good_tab;
  g_rej  t_rej_tab;

  PROCEDURE add_rej (p_stg NUMBER, p_gbif VARCHAR2, p_code VARCHAR2) IS
    v_i PLS_INTEGER := g_rej.COUNT + 1;
  BEGIN
    g_rej(v_i).stg_row_id  := p_stg;
    g_rej(v_i).gbif_text   := p_gbif;
    g_rej(v_i).reason_code := p_code;
  END add_rej;

  FUNCTION safe_date (p_text VARCHAR2) RETURN DATE IS
  BEGIN
    RETURN TO_DATE(p_text, 'YYYY-MM-DD');
  EXCEPTION
    WHEN OTHERS THEN RETURN NULL;
  END safe_date;

  PROCEDURE parse_event_date (p_text  VARCHAR2, p_day NUMBER, p_month NUMBER,
                              p_year  NUMBER,
                              p_start OUT DATE, p_end OUT DATE,
                              p_prec  OUT VARCHAR2) IS
    v_slash PLS_INTEGER := INSTR(p_text, '/');
  BEGIN
    p_start := NULL; p_end := NULL; p_prec := NULL;

    IF v_slash > 0 THEN
      p_start := safe_date(SUBSTR(p_text, 1, 10));
      p_end   := safe_date(SUBSTR(p_text, v_slash + 1, 10));
      IF p_start IS NOT NULL AND p_end IS NOT NULL AND p_end >= p_start THEN
        p_prec := 'RANGE';
        RETURN;
      END IF;
      p_start := NULL; p_end := NULL;
    END IF;

    IF p_year IS NOT NULL THEN
      IF p_month IS NOT NULL AND p_day IS NOT NULL THEN
        p_start := safe_date(LPAD(p_year,4,'0') || '-' || LPAD(p_month,2,'0')
                             || '-' || LPAD(p_day,2,'0'));
        IF p_start IS NOT NULL THEN p_prec := 'DAY'; RETURN; END IF;
      END IF;
      IF p_month IS NOT NULL THEN
        p_start := safe_date(LPAD(p_year,4,'0') || '-' || LPAD(p_month,2,'0') || '-01');
        IF p_start IS NOT NULL THEN p_prec := 'MONTH'; RETURN; END IF;
      END IF;
      p_start := safe_date(LPAD(p_year,4,'0') || '-01-01');
      IF p_start IS NOT NULL THEN p_prec := 'YEAR'; RETURN; END IF;
    END IF;

    p_start := safe_date(SUBSTR(p_text, 1, 4) || '-01-01');
    IF p_start IS NOT NULL THEN p_prec := 'YEAR'; END IF;
  END parse_event_date;

  PROCEDURE reset_load IS
  BEGIN
    DELETE FROM sightings     WHERE load_run_id IS NOT NULL;
    DELETE FROM rejected_rows;
    DELETE FROM load_runs;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Load data cleared.');
  END reset_load;

  PROCEDURE run_load IS
    v_run      load_runs.load_run_id%TYPE;
    v_rows     t_stg_tab;
    r          c_stg%ROWTYPE;
    v_before   PLS_INTEGER;
    v_start    DATE;
    v_end      DATE;
    v_prec     VARCHAR2(10);
    v_read     PLS_INTEGER := 0;
    v_exists   PLS_INTEGER;
    v_loaded   PLS_INTEGER;
    v_rejected PLS_INTEGER;
    v_g        PLS_INTEGER;
    v_msg      VARCHAR2(500);
  BEGIN
    SELECT COUNT(*) INTO v_exists FROM sightings WHERE load_run_id IS NOT NULL;
    IF v_exists > 0 THEN
      RAISE_APPLICATION_ERROR(-20005,
        'Already loaded. Run pkg_loader.reset_load first.');
    END IF;

    EXECUTE IMMEDIATE 'ALTER SESSION SET NLS_NUMERIC_CHARACTERS = ''.,''';

    INSERT INTO load_runs (status) VALUES ('RUNNING')
      RETURNING load_run_id INTO v_run;
    COMMIT;

    g_good.DELETE;
    g_rej.DELETE;

    OPEN c_stg;
    LOOP
      FETCH c_stg BULK COLLECT INTO v_rows LIMIT c_batch_size;
      EXIT WHEN v_rows.COUNT = 0;
      v_read := v_read + v_rows.COUNT;

      FOR i IN 1 .. v_rows.COUNT LOOP
        r        := v_rows(i);
        v_before := g_rej.COUNT;

        IF r.species_id IS NULL THEN
          add_rej(r.stg_row_id, r.gbif_text, 'NO_SPECIES');
        END IF;

        IF r.lat IS NULL OR r.lon IS NULL THEN
          add_rej(r.stg_row_id, r.gbif_text, 'NO_COORDINATES');
        ELSIF r.lat NOT BETWEEN c_min_lat AND c_max_lat
           OR r.lon NOT BETWEEN c_min_lon AND c_max_lon THEN
          add_rej(r.stg_row_id, r.gbif_text, 'OUTSIDE_RWANDA');
        END IF;

        v_start := NULL; v_end := NULL; v_prec := NULL;
        IF r.event_date IS NULL THEN
          add_rej(r.stg_row_id, r.gbif_text, 'NO_EVENT_DATE');
        ELSE
          parse_event_date(r.event_date, r.ev_day, r.ev_month, r.ev_year,
                           v_start, v_end, v_prec);
          IF v_start IS NULL THEN
            add_rej(r.stg_row_id, r.gbif_text, 'NO_EVENT_DATE');
          ELSIF EXTRACT(YEAR FROM v_start) < c_min_year THEN
            add_rej(r.stg_row_id, r.gbif_text, 'IMPLAUSIBLE_YEAR');
          END IF;
        END IF;

        IF r.cnt IS NOT NULL AND r.cnt <= 0 THEN
          add_rej(r.stg_row_id, r.gbif_text, 'COUNT_NOT_POSITIVE');
        END IF;

        IF r.dup_rank > 1 THEN
          add_rej(r.stg_row_id, r.gbif_text, 'DUPLICATE_SIGHTING');
        END IF;

        IF g_rej.COUNT = v_before THEN
          v_g := g_good.COUNT + 1;
          g_good(v_g).stg_row_id  := r.stg_row_id;
          g_good(v_g).gbif_num    := r.gbif_num;
          g_good(v_g).species_id  := r.species_id;
          g_good(v_g).dataset_id  := r.dataset_id;
          g_good(v_g).park_id     := r.park_id;
          g_good(v_g).event_date  := v_start;
          g_good(v_g).event_end   := v_end;
          g_good(v_g).date_prec   := v_prec;
          g_good(v_g).lat         := r.lat;
          g_good(v_g).lon         := r.lon;
          g_good(v_g).locality    := r.locality;
          g_good(v_g).province    := SUBSTR(r.state_province, 1, 100);
          g_good(v_g).cnt         := r.cnt;
          g_good(v_g).cnt_flag    := CASE
                                       WHEN r.cnt IS NULL THEN 'COUNT_MISSING'
                                       WHEN r.cnt > c_large_count THEN 'COUNT_LARGE'
                                     END;
          g_good(v_g).basis       := SUBSTR(NVL(r.basis_of_record, 'UNKNOWN'), 1, 30);
          g_good(v_g).recorded_by := r.recorded_by;
          g_good(v_g).license     := SUBSTR(r.license, 1, 100);
        END IF;
      END LOOP;

      IF g_good.COUNT > 0 THEN
        BEGIN
          FORALL k IN 1 .. g_good.COUNT SAVE EXCEPTIONS
            INSERT INTO sightings
              (gbif_id, species_id, dataset_id, park_id, load_run_id,
               event_date, event_date_end, date_precision, latitude, longitude,
               locality, state_province, individual_count, count_flag,
               basis_of_record, recorded_by, license)
            VALUES
              (g_good(k).gbif_num, g_good(k).species_id, g_good(k).dataset_id,
               g_good(k).park_id, v_run,
               g_good(k).event_date, g_good(k).event_end, g_good(k).date_prec,
               g_good(k).lat, g_good(k).lon,
               g_good(k).locality, g_good(k).province, g_good(k).cnt,
               g_good(k).cnt_flag, g_good(k).basis, g_good(k).recorded_by,
               g_good(k).license);
        EXCEPTION
          WHEN e_bulk_errors THEN
            FOR j IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
              add_rej(g_good(SQL%BULK_EXCEPTIONS(j).ERROR_INDEX).stg_row_id,
                      TO_CHAR(g_good(SQL%BULK_EXCEPTIONS(j).ERROR_INDEX).gbif_num),
                      'LOAD_ERROR');
            END LOOP;
        END;
      END IF;

      IF g_rej.COUNT > 0 THEN
        FORALL k IN 1 .. g_rej.COUNT
          INSERT INTO rejected_rows (load_run_id, stg_row_id, gbif_id, reason_code)
          VALUES (v_run, g_rej(k).stg_row_id, g_rej(k).gbif_text, g_rej(k).reason_code);
      END IF;

      g_good.DELETE;
      g_rej.DELETE;
    END LOOP;
    CLOSE c_stg;

    SELECT COUNT(*) INTO v_loaded FROM sightings WHERE load_run_id = v_run;
    SELECT COUNT(DISTINCT stg_row_id) INTO v_rejected
      FROM rejected_rows WHERE load_run_id = v_run;

    UPDATE load_runs
       SET finished_at   = SYSTIMESTAMP,
           rows_read     = v_read,
           rows_loaded   = v_loaded,
           rows_rejected = v_rejected,
           status        = 'SUCCESS'
     WHERE load_run_id = v_run;
    COMMIT;

    print_report(v_run);

  EXCEPTION
    WHEN OTHERS THEN
      v_msg := SUBSTR(SQLERRM, 1, 500);
      IF c_stg%ISOPEN THEN CLOSE c_stg; END IF;
      ROLLBACK;
      IF v_run IS NOT NULL THEN
        UPDATE load_runs
           SET status = 'FAILED', finished_at = SYSTIMESTAMP,
               notes  = v_msg
         WHERE load_run_id = v_run;
        COMMIT;
      END IF;
      RAISE_APPLICATION_ERROR(-20005, 'Load failed: ' || v_msg);
  END run_load;

  PROCEDURE print_report (p_load_run_id NUMBER DEFAULT NULL) IS
    v_id  load_runs.load_run_id%TYPE := p_load_run_id;
    lr    load_runs%ROWTYPE;
  BEGIN
    IF v_id IS NULL THEN
      SELECT MAX(load_run_id) INTO v_id FROM load_runs;
    END IF;
    SELECT * INTO lr FROM load_runs WHERE load_run_id = v_id;

    DBMS_OUTPUT.PUT_LINE('===== LOAD REPORT, run ' || lr.load_run_id || ' (' || lr.status || ') =====');
    DBMS_OUTPUT.PUT_LINE('Rows read     : ' || lr.rows_read);
    DBMS_OUTPUT.PUT_LINE('Rows loaded   : ' || lr.rows_loaded);
    DBMS_OUTPUT.PUT_LINE('Rows rejected : ' || lr.rows_rejected);
    DBMS_OUTPUT.PUT_LINE('Check (loaded + rejected = read): ' ||
      CASE WHEN lr.rows_loaded + lr.rows_rejected = lr.rows_read THEN 'OK' ELSE 'MISMATCH' END);
    DBMS_OUTPUT.PUT_LINE('--- Rejections by reason (a row can have several) ---');
    FOR x IN (SELECT reason_code, COUNT(*) AS n FROM rejected_rows
               WHERE load_run_id = v_id GROUP BY reason_code ORDER BY n DESC) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(x.reason_code, 22) || x.n);
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('--- Kept rows flagged ---');
    FOR x IN (SELECT NVL(count_flag, '(no flag)') AS flag, COUNT(*) AS n FROM sightings
               WHERE load_run_id = v_id GROUP BY count_flag ORDER BY n DESC) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(x.flag, 22) || x.n);
    END LOOP;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      DBMS_OUTPUT.PUT_LINE('No load run found.');
  END print_report;

END pkg_loader;
/

SELECT object_type, status FROM user_objects
WHERE object_name = 'PKG_LOADER' ORDER BY object_type;
