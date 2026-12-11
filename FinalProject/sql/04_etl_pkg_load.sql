-- =====================================================================
-- Script  : 04_etl_pkg_load.sql
-- Project : CineRate - movie rating and recommendation system
-- Student : BARAHIRA SHIMWA ORGAN   ID: 28993
-- Run as  : CINERATE on XEPDB1   (after 03)
-- Purpose : PL/SQL ETL.  Staging (text) -> validation in PL/SQL ->
--           production tables with BULK COLLECT (read) and FORALL (write).
--           Every bad row is kept in LOAD_REJECTS with its reason.
-- Entry   : EXEC pkg_load.run_load(p_user_id => 1);      -- admin_alice
-- Reject reasons produced here
--   VIEWERS : MISSING_VALUE, NOT_NUMERIC, AGE_OUTLIER, BAD_GENDER,
--             UNKNOWN_OCCUPATION, DUPLICATE_VIEWER
--   MOVIES  : MISSING_VALUE, NOT_NUMERIC, MISSING_TITLE, MISSING_RELEASE_DATE,
--             BAD_DATE_FORMAT, DATE_OUTLIER, DUPLICATE_MOVIE
--   RATINGS : MISSING_VALUE, NOT_NUMERIC, RATING_OUT_OF_RANGE, BAD_TIMESTAMP,
--             DUPLICATE_RATING, ORPHAN_REFERENCE (viewer or movie not loaded)
-- Note    : a load is a batch job, so it COMMITs by itself at the end
--           (the one place in the project that commits inside a procedure).
-- =====================================================================
SET DEFINE OFF
SET SERVEROUTPUT ON SIZE UNLIMITED

CREATE OR REPLACE PACKAGE pkg_load AS
  -- copy the raw files (external tables) into the staging tables
  PROCEDURE stage_all;

  -- the whole load; p_restage => FALSE keeps the staging rows as they are
  -- (used in the demo to load a few deliberately dirty rows)
  PROCEDURE run_load (p_user_id IN NUMBER, p_restage IN BOOLEAN DEFAULT TRUE);

  -- printed report of one run (the latest when p_run is NULL)
  PROCEDURE run_report (p_run IN NUMBER DEFAULT NULL);
END pkg_load;
/

CREATE OR REPLACE PACKAGE BODY pkg_load AS
  c_batch CONSTANT PLS_INTEGER := 1000;      -- LIMIT for BULK COLLECT, size of FORALL batches

  TYPE t_vc   IS TABLE OF VARCHAR2(4000) INDEX BY PLS_INTEGER;
  TYPE t_num  IS TABLE OF NUMBER         INDEX BY PLS_INTEGER;
  TYPE t_date IS TABLE OF DATE           INDEX BY PLS_INTEGER;
  TYPE t_flag IS TABLE OF BOOLEAN        INDEX BY PLS_INTEGER;
  TYPE t_map  IS TABLE OF NUMBER         INDEX BY VARCHAR2(60);

  e_bulk EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_bulk, -24381);     -- some rows of a FORALL ... SAVE EXCEPTIONS failed

  g_run        NUMBER;                       -- current load_run_id
  g_rej_src    t_vc;                         -- reject buffer (written with one FORALL)
  g_rej_raw    t_vc;
  g_rej_reason t_vc;

  -- ---------------------------------------------------------
  -- reject buffer
  -- ---------------------------------------------------------
  PROCEDURE flush_rejects IS
  BEGIN
    IF g_rej_src.COUNT = 0 THEN
      RETURN;
    END IF;
    FORALL i IN 1 .. g_rej_src.COUNT
      INSERT INTO load_rejects (load_run_id, source_name, raw_row, reason)
      VALUES (g_run, g_rej_src(i), g_rej_raw(i), g_rej_reason(i));
    g_rej_src.DELETE;
    g_rej_raw.DELETE;
    g_rej_reason.DELETE;
  END flush_rejects;

  PROCEDURE add_reject (p_src IN VARCHAR2, p_raw IN VARCHAR2, p_reason IN VARCHAR2) IS
    n PLS_INTEGER := g_rej_src.COUNT + 1;
  BEGIN
    g_rej_src(n)    := p_src;
    g_rej_raw(n)    := SUBSTR(p_raw, 1, 500);
    g_rej_reason(n) := p_reason;
    IF n >= c_batch THEN
      flush_rejects;
    END IF;
  END add_reject;

  -- ORA code of a failed FORALL row -> reject reason
  FUNCTION reason_of (p_code IN NUMBER, p_duplicate IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE p_code
             WHEN 1     THEN p_duplicate          -- unique / primary key violated
             WHEN 2291  THEN 'ORPHAN_REFERENCE'   -- parent row does not exist
             WHEN 2290  THEN 'CHECK_VIOLATION'
             WHEN 1400  THEN 'MISSING_VALUE'
             WHEN 12899 THEN 'VALUE_TOO_LONG'
             ELSE 'DB_ERROR_' || p_code
           END;
  END reason_of;

  FUNCTION is_int (p IN VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    IF p IS NOT NULL AND REGEXP_LIKE(p, '^[0-9]+$') THEN
      RETURN TRUE;
    END IF;
    RETURN FALSE;
  END is_int;

  FUNCTION parse_date (p IN VARCHAR2) RETURN DATE IS
  BEGIN
    RETURN TO_DATE(TRIM(p), 'DD-Mon-YYYY', 'NLS_DATE_LANGUAGE=ENGLISH');
  EXCEPTION
    WHEN OTHERS THEN
      RETURN NULL;
  END parse_date;

  -- ---------------------------------------------------------
  -- 1. raw files -> staging
  -- ---------------------------------------------------------
  PROCEDURE stage_all IS
  BEGIN
    EXECUTE IMMEDIATE 'TRUNCATE TABLE stg_ratings';
    EXECUTE IMMEDIATE 'TRUNCATE TABLE stg_movies';
    EXECUTE IMMEDIATE 'TRUNCATE TABLE stg_viewers';

    INSERT INTO stg_viewers (user_id, age, gender, occupation, zip)
    SELECT user_id, age, gender, occupation, zip FROM ext_ml_users;

    INSERT INTO stg_movies (item_id, title, release_date, video_release_date, imdb_url,
                            g00, g01, g02, g03, g04, g05, g06, g07, g08, g09,
                            g10, g11, g12, g13, g14, g15, g16, g17, g18)
    SELECT item_id, title, release_date, video_release_date, imdb_url,
           g00, g01, g02, g03, g04, g05, g06, g07, g08, g09,
           g10, g11, g12, g13, g14, g15, g16, g17, g18
      FROM ext_ml_items;

    INSERT INTO stg_ratings (user_id, item_id, rating, ts)
    SELECT user_id, item_id, rating, ts FROM ext_ml_ratings;
    COMMIT;
  END stage_all;

  -- ---------------------------------------------------------
  -- 2. small lookup tables (genres, occupations)
  -- ---------------------------------------------------------
  PROCEDURE load_lookups IS
  BEGIN
    MERGE INTO genres g
    USING (SELECT TO_NUMBER(TRIM(genre_id)) AS gid, TRIM(genre_name) AS gname
             FROM ext_ml_genres
            WHERE TRIM(genre_name) IS NOT NULL
              AND REGEXP_LIKE(TRIM(genre_id), '^[0-9]+$')) s
       ON (g.genre_id = s.gid)
     WHEN NOT MATCHED THEN
       INSERT (genre_id, genre_name) VALUES (s.gid, s.gname);

    MERGE INTO occupations o
    USING (SELECT DISTINCT TRIM(occupation_name) AS oname
             FROM ext_ml_occupations
            WHERE TRIM(occupation_name) IS NOT NULL) s
       ON (o.occupation_name = s.oname)
     WHEN NOT MATCHED THEN
       INSERT (occupation_name) VALUES (s.oname);
  END load_lookups;

  -- ---------------------------------------------------------
  -- 3. viewers
  -- ---------------------------------------------------------
  PROCEDURE load_viewers (o_read OUT PLS_INTEGER, o_ok OUT PLS_INTEGER) IS
    CURSOR c_stg IS
      SELECT user_id, age, gender, occupation, zip
        FROM stg_viewers WHERE processed = 'N' ORDER BY row_id;

    a_uid t_vc;  a_age t_vc;  a_gen t_vc;  a_occ t_vc;  a_zip t_vc;     -- one batch read
    g_id  t_num; g_ag  t_num; g_gn  t_vc;  g_oc  t_num; g_zp  t_vc;  g_raw t_vc;   -- good rows
    m_occ t_map;
    n     PLS_INTEGER;
    v_raw VARCHAR2(600);
    v_gen VARCHAR2(10);
    v_idx t_num;  v_code t_num;  v_ex PLS_INTEGER;
  BEGIN
    o_read := 0;
    o_ok   := 0;
    FOR r IN (SELECT occupation_id, occupation_name FROM occupations) LOOP
      m_occ(LOWER(r.occupation_name)) := r.occupation_id;
    END LOOP;

    OPEN c_stg;
    LOOP
      FETCH c_stg BULK COLLECT INTO a_uid, a_age, a_gen, a_occ, a_zip LIMIT c_batch;
      EXIT WHEN a_uid.COUNT = 0;
      o_read := o_read + a_uid.COUNT;
      n := 0;
      g_id.DELETE; g_ag.DELETE; g_gn.DELETE; g_oc.DELETE; g_zp.DELETE; g_raw.DELETE;

      FOR i IN 1 .. a_uid.COUNT LOOP
        v_raw := a_uid(i) || '|' || a_age(i) || '|' || a_gen(i) || '|' || a_occ(i) || '|' || a_zip(i);
        v_gen := UPPER(TRIM(a_gen(i)));
        IF a_uid(i) IS NULL OR a_age(i) IS NULL OR v_gen IS NULL OR a_occ(i) IS NULL THEN
          add_reject('VIEWERS', v_raw, 'MISSING_VALUE');
        ELSIF NOT is_int(TRIM(a_uid(i))) OR NOT is_int(TRIM(a_age(i))) THEN
          add_reject('VIEWERS', v_raw, 'NOT_NUMERIC');
        ELSIF TO_NUMBER(TRIM(a_age(i))) NOT BETWEEN 5 AND 100 THEN
          add_reject('VIEWERS', v_raw, 'AGE_OUTLIER');
        ELSIF v_gen NOT IN ('M', 'F') THEN
          add_reject('VIEWERS', v_raw, 'BAD_GENDER');
        ELSIF NOT m_occ.EXISTS(LOWER(TRIM(a_occ(i)))) THEN
          add_reject('VIEWERS', v_raw, 'UNKNOWN_OCCUPATION');
        ELSE
          n := n + 1;
          g_id(n)  := TO_NUMBER(TRIM(a_uid(i)));
          g_ag(n)  := TO_NUMBER(TRIM(a_age(i)));
          g_gn(n)  := v_gen;
          g_oc(n)  := m_occ(LOWER(TRIM(a_occ(i))));
          g_zp(n)  := SUBSTR(TRIM(a_zip(i)), 1, 10);
          g_raw(n) := v_raw;
        END IF;
      END LOOP;

      IF n > 0 THEN
        BEGIN
          FORALL i IN 1 .. n SAVE EXCEPTIONS
            INSERT INTO viewers (viewer_id, age, gender, occupation_id, zip_code)
            VALUES (g_id(i), g_ag(i), g_gn(i), g_oc(i), g_zp(i));
          o_ok := o_ok + n;
        EXCEPTION
          WHEN e_bulk THEN
            v_ex := SQL%BULK_EXCEPTIONS.COUNT;          -- copy first: add_reject runs more DML
            FOR j IN 1 .. v_ex LOOP
              v_idx(j)  := SQL%BULK_EXCEPTIONS(j).ERROR_INDEX;
              v_code(j) := SQL%BULK_EXCEPTIONS(j).ERROR_CODE;
            END LOOP;
            o_ok := o_ok + n - v_ex;
            FOR j IN 1 .. v_ex LOOP
              add_reject('VIEWERS', g_raw(v_idx(j)), reason_of(v_code(j), 'DUPLICATE_VIEWER'));
            END LOOP;
        END;
      END IF;
    END LOOP;
    CLOSE c_stg;

    UPDATE stg_viewers SET processed = 'Y' WHERE processed = 'N';
  END load_viewers;

  -- ---------------------------------------------------------
  -- 4. movies (+ their genres)
  -- ---------------------------------------------------------
  PROCEDURE load_movies (o_read OUT PLS_INTEGER, o_ok OUT PLS_INTEGER) IS
    CURSOR c_stg IS
      SELECT item_id, title, release_date, imdb_url,
             NVL(TRIM(g00),'0') || NVL(TRIM(g01),'0') || NVL(TRIM(g02),'0') || NVL(TRIM(g03),'0') ||
             NVL(TRIM(g04),'0') || NVL(TRIM(g05),'0') || NVL(TRIM(g06),'0') || NVL(TRIM(g07),'0') ||
             NVL(TRIM(g08),'0') || NVL(TRIM(g09),'0') || NVL(TRIM(g10),'0') || NVL(TRIM(g11),'0') ||
             NVL(TRIM(g12),'0') || NVL(TRIM(g13),'0') || NVL(TRIM(g14),'0') || NVL(TRIM(g15),'0') ||
             NVL(TRIM(g16),'0') || NVL(TRIM(g17),'0') || NVL(TRIM(g18),'0') AS flags
        FROM stg_movies WHERE processed = 'N' ORDER BY row_id;

    a_id t_vc; a_title t_vc; a_rel t_vc; a_url t_vc; a_flags t_vc;           -- one batch read
    g_id t_num; g_tt t_vc; g_dt t_date; g_ur t_vc; g_fl t_vc; g_raw t_vc;    -- good rows
    mg_movie t_num; mg_genre t_num;                                          -- movie_genres rows
    f_failed t_flag;
    n PLS_INTEGER;  k PLS_INTEGER;
    v_raw VARCHAR2(900);
    v_title VARCHAR2(300);
    v_date DATE;
    v_idx t_num;  v_code t_num;  v_ex PLS_INTEGER;
  BEGIN
    o_read := 0;
    o_ok   := 0;
    OPEN c_stg;
    LOOP
      FETCH c_stg BULK COLLECT INTO a_id, a_title, a_rel, a_url, a_flags LIMIT c_batch;
      EXIT WHEN a_id.COUNT = 0;
      o_read := o_read + a_id.COUNT;
      n := 0;
      g_id.DELETE; g_tt.DELETE; g_dt.DELETE; g_ur.DELETE; g_fl.DELETE; g_raw.DELETE;
      f_failed.DELETE; mg_movie.DELETE; mg_genre.DELETE;

      FOR i IN 1 .. a_id.COUNT LOOP
        v_raw   := a_id(i) || '|' || a_title(i) || '|' || a_rel(i);
        v_title := TRIM(a_title(i));
        v_date  := parse_date(a_rel(i));
        IF a_id(i) IS NULL THEN
          add_reject('MOVIES', v_raw, 'MISSING_VALUE');
        ELSIF NOT is_int(TRIM(a_id(i))) THEN
          add_reject('MOVIES', v_raw, 'NOT_NUMERIC');
        ELSIF v_title IS NULL OR LOWER(v_title) = 'unknown' THEN
          add_reject('MOVIES', v_raw, 'MISSING_TITLE');
        ELSIF TRIM(a_rel(i)) IS NULL THEN
          add_reject('MOVIES', v_raw, 'MISSING_RELEASE_DATE');
        ELSIF v_date IS NULL THEN
          add_reject('MOVIES', v_raw, 'BAD_DATE_FORMAT');
        ELSIF v_date < DATE '1900-01-01' OR v_date > ADD_MONTHS(SYSDATE, 24) THEN
          add_reject('MOVIES', v_raw, 'DATE_OUTLIER');
        ELSE
          n := n + 1;
          g_id(n)  := TO_NUMBER(TRIM(a_id(i)));
          g_tt(n)  := SUBSTR(v_title, 1, 200);
          g_dt(n)  := v_date;
          g_ur(n)  := SUBSTR(TRIM(a_url(i)), 1, 300);
          g_fl(n)  := a_flags(i);
          g_raw(n) := v_raw;
        END IF;
      END LOOP;

      IF n > 0 THEN
        BEGIN
          FORALL i IN 1 .. n SAVE EXCEPTIONS
            INSERT INTO movies (movie_id, title, release_date, imdb_url)
            VALUES (g_id(i), g_tt(i), g_dt(i), g_ur(i));
          o_ok := o_ok + n;
        EXCEPTION
          WHEN e_bulk THEN
            v_ex := SQL%BULK_EXCEPTIONS.COUNT;
            FOR j IN 1 .. v_ex LOOP
              v_idx(j)  := SQL%BULK_EXCEPTIONS(j).ERROR_INDEX;
              v_code(j) := SQL%BULK_EXCEPTIONS(j).ERROR_CODE;
            END LOOP;
            o_ok := o_ok + n - v_ex;
            FOR j IN 1 .. v_ex LOOP
              f_failed(v_idx(j)) := TRUE;
              add_reject('MOVIES', g_raw(v_idx(j)), reason_of(v_code(j), 'DUPLICATE_MOVIE'));
            END LOOP;
        END;

        -- genres of the movies that were really inserted (flag string: position 1 = genre 0)
        k := 0;
        FOR i IN 1 .. n LOOP
          IF NOT f_failed.EXISTS(i) THEN
            FOR gpos IN 1 .. 19 LOOP
              IF SUBSTR(g_fl(i), gpos, 1) = '1' THEN
                k := k + 1;
                mg_movie(k) := g_id(i);
                mg_genre(k) := gpos - 1;
              END IF;
            END LOOP;
          END IF;
        END LOOP;
        IF k > 0 THEN
          FORALL i IN 1 .. k
            INSERT INTO movie_genres (movie_id, genre_id) VALUES (mg_movie(i), mg_genre(i));
        END IF;
      END IF;
    END LOOP;
    CLOSE c_stg;

    UPDATE stg_movies SET processed = 'Y' WHERE processed = 'N';
  END load_movies;

  -- ---------------------------------------------------------
  -- 5. ratings (the big table)
  -- ---------------------------------------------------------
  PROCEDURE load_ratings (o_read OUT PLS_INTEGER, o_ok OUT PLS_INTEGER) IS
    CURSOR c_stg IS
      SELECT user_id, item_id, rating, ts
        FROM stg_ratings WHERE processed = 'N' ORDER BY row_id;

    a_user t_vc; a_item t_vc; a_rat t_vc; a_ts t_vc;               -- one batch read
    g_vw t_num; g_mv t_num; g_rt t_num; g_dt t_date; g_raw t_vc;   -- good rows
    n PLS_INTEGER;
    v_raw VARCHAR2(200);
    v_date DATE;
    v_idx t_num;  v_code t_num;  v_ex PLS_INTEGER;
  BEGIN
    o_read := 0;
    o_ok   := 0;
    OPEN c_stg;
    LOOP
      FETCH c_stg BULK COLLECT INTO a_user, a_item, a_rat, a_ts LIMIT c_batch;
      EXIT WHEN a_user.COUNT = 0;
      o_read := o_read + a_user.COUNT;
      n := 0;
      g_vw.DELETE; g_mv.DELETE; g_rt.DELETE; g_dt.DELETE; g_raw.DELETE;

      FOR i IN 1 .. a_user.COUNT LOOP
        v_raw := a_user(i) || '|' || a_item(i) || '|' || a_rat(i) || '|' || a_ts(i);
        v_date := NULL;
        IF is_int(TRIM(a_ts(i))) AND LENGTH(TRIM(a_ts(i))) <= 10 THEN
          v_date := DATE '1970-01-01' + TO_NUMBER(TRIM(a_ts(i))) / 86400;   -- Unix time -> date
        END IF;

        IF a_user(i) IS NULL OR a_item(i) IS NULL OR a_rat(i) IS NULL OR a_ts(i) IS NULL THEN
          add_reject('RATINGS', v_raw, 'MISSING_VALUE');
        ELSIF NOT is_int(TRIM(a_user(i))) OR NOT is_int(TRIM(a_item(i)))
              OR NOT is_int(TRIM(a_rat(i))) OR v_date IS NULL THEN
          add_reject('RATINGS', v_raw, 'NOT_NUMERIC');
        ELSIF TO_NUMBER(TRIM(a_rat(i))) NOT BETWEEN pkg_rules.c_min_rating AND pkg_rules.c_max_rating THEN
          add_reject('RATINGS', v_raw, 'RATING_OUT_OF_RANGE');
        ELSIF v_date < DATE '1995-01-01' OR v_date > SYSDATE THEN
          add_reject('RATINGS', v_raw, 'BAD_TIMESTAMP');
        ELSE
          n := n + 1;
          g_vw(n)  := TO_NUMBER(TRIM(a_user(i)));
          g_mv(n)  := TO_NUMBER(TRIM(a_item(i)));
          g_rt(n)  := TO_NUMBER(TRIM(a_rat(i)));
          g_dt(n)  := v_date;
          g_raw(n) := v_raw;
        END IF;
      END LOOP;

      IF n > 0 THEN
        BEGIN
          FORALL i IN 1 .. n SAVE EXCEPTIONS
            INSERT INTO ratings (viewer_id, movie_id, rating, rated_at, status, source)
            VALUES (g_vw(i), g_mv(i), g_rt(i), g_dt(i), 'APPROVED', 'MOVIELENS');
          o_ok := o_ok + n;
        EXCEPTION
          WHEN e_bulk THEN
            v_ex := SQL%BULK_EXCEPTIONS.COUNT;
            FOR j IN 1 .. v_ex LOOP
              v_idx(j)  := SQL%BULK_EXCEPTIONS(j).ERROR_INDEX;
              v_code(j) := SQL%BULK_EXCEPTIONS(j).ERROR_CODE;
            END LOOP;
            o_ok := o_ok + n - v_ex;
            FOR j IN 1 .. v_ex LOOP
              add_reject('RATINGS', g_raw(v_idx(j)), reason_of(v_code(j), 'DUPLICATE_RATING'));
            END LOOP;
        END;
      END IF;
    END LOOP;
    CLOSE c_stg;

    UPDATE stg_ratings SET processed = 'Y' WHERE processed = 'N';
  END load_ratings;

  -- ---------------------------------------------------------
  -- 6. movie statistics (one set-based statement after the load)
  -- ---------------------------------------------------------
  PROCEDURE refresh_movie_stats IS
  BEGIN
    UPDATE movies m
       SET (m.rating_count, m.avg_rating) =
           (SELECT COUNT(*), ROUND(AVG(r.rating), 2)
              FROM ratings r
             WHERE r.movie_id = m.movie_id AND r.status = 'APPROVED');
  END refresh_movie_stats;

  -- ---------------------------------------------------------
  -- report
  -- ---------------------------------------------------------
  PROCEDURE run_report (p_run IN NUMBER DEFAULT NULL) IS
    v_run  load_runs%ROWTYPE;
    v_id   NUMBER := p_run;
    v_secs NUMBER;
  BEGIN
    IF v_id IS NULL THEN
      SELECT MAX(load_run_id) INTO v_id FROM load_runs;
    END IF;
    SELECT * INTO v_run FROM load_runs WHERE load_run_id = v_id;
    v_secs := ROUND((CAST(NVL(v_run.finished_at, SYSTIMESTAMP) AS DATE)
                   - CAST(v_run.started_at AS DATE)) * 86400);

    DBMS_OUTPUT.PUT_LINE('Load run ' || v_run.load_run_id || ' started '
                         || TO_CHAR(v_run.started_at, 'DD-MON-YYYY HH24:MI:SS') || '  status ' || v_run.status);
    DBMS_OUTPUT.PUT_LINE('Rows read from staging ............ ' || TO_CHAR(v_run.rows_read,     'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Rows loaded into production ....... ' || TO_CHAR(v_run.rows_loaded,   'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Rows rejected ..................... ' || TO_CHAR(v_run.rows_rejected, 'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Rejected by source and reason:');
    FOR r IN (SELECT source_name, reason, COUNT(*) AS n
                FROM load_rejects WHERE load_run_id = v_id
               GROUP BY source_name, reason ORDER BY source_name, reason) LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.source_name || ' / ' || r.reason, 42, ' ') || LPAD(TO_CHAR(r.n), 8));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Load time ' || v_secs || ' s (BULK COLLECT LIMIT ' || c_batch || ', FORALL)');
  END run_report;

  -- ---------------------------------------------------------
  -- the whole load
  -- ---------------------------------------------------------
  PROCEDURE run_load (p_user_id IN NUMBER, p_restage IN BOOLEAN DEFAULT TRUE) IS
    v_vr PLS_INTEGER; v_vo PLS_INTEGER;
    v_mr PLS_INTEGER; v_mo PLS_INTEGER;
    v_rr PLS_INTEGER; v_ro PLS_INTEGER;
    v_read PLS_INTEGER; v_ok PLS_INTEGER;
  BEGIN
    pkg_security.check_access(p_user_id, 'RUN_LOAD');           -- R3

    g_rej_src.DELETE;  g_rej_raw.DELETE;  g_rej_reason.DELETE;   -- empty reject buffer
    INSERT INTO load_runs (started_by, status) VALUES (p_user_id, 'RUNNING')
    RETURNING load_run_id INTO g_run;
    COMMIT;

    pkg_security.set_bulk_load(TRUE);                            -- row triggers step aside
    IF p_restage THEN
      stage_all;
    END IF;
    load_lookups;
    load_viewers(v_vr, v_vo);
    load_movies (v_mr, v_mo);
    load_ratings(v_rr, v_ro);
    flush_rejects;
    refresh_movie_stats;
    pkg_security.set_bulk_load(FALSE);

    v_read := v_vr + v_mr + v_rr;
    v_ok   := v_vo + v_mo + v_ro;
    UPDATE load_runs
       SET finished_at = SYSTIMESTAMP, rows_read = v_read, rows_loaded = v_ok,
           rows_rejected = v_read - v_ok, status = 'DONE'
     WHERE load_run_id = g_run;

    INSERT INTO audit_log (app_user, action, table_name, record_id, new_value)
    VALUES (pkg_security.current_user_name, 'LOAD', 'LOAD_RUNS', TO_CHAR(g_run),
            'read ' || v_read || ', loaded ' || v_ok || ', rejected ' || (v_read - v_ok));
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('  viewers: read ' || v_vr || ', loaded ' || v_vo
                         || ' | movies: read ' || v_mr || ', loaded ' || v_mo
                         || ' | ratings: read ' || v_rr || ', loaded ' || v_ro);
    run_report(g_run);
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      pkg_security.set_bulk_load(FALSE);
      IF g_run IS NOT NULL THEN
        UPDATE load_runs SET status = 'FAILED', finished_at = SYSTIMESTAMP
         WHERE load_run_id = g_run AND status = 'RUNNING';
        COMMIT;
      END IF;
      RAISE;
  END run_load;
END pkg_load;
/

PROMPT === Compilation errors (expect: no rows selected) ===
SELECT name, type, line, text FROM user_errors WHERE name = 'PKG_LOAD' ORDER BY type, sequence;
