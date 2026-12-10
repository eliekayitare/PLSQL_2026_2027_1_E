-- =====================================================================
-- AeroState: 07_loader_pkg.sql   (run as AEROSTATE)
-- AEROSTATE_LOADER: moves clean data from STG_FLIGHTS into the real
-- tables. Bad rows go to REJECTED_ROWS with a reason. A summary row is
-- written to LOAD_REPORT.
-- Needs: aerostate_security (05) and trigger trg_flights_derive (06).
-- =====================================================================
-- FLOW OF run_load:  1) check the user is an ADMIN
--   2) fill carriers / airports / routes   3) check each staging row and
--   insert the good ones in batches (BULK COLLECT + FORALL)  4) keep the bad
--   ones in REJECTED_ROWS with a reason   5) insert delay causes
--   6) write the summary row in LOAD_REPORT.
CREATE OR REPLACE PACKAGE aerostate_loader AS
  -- Admin-only. Loads reference data, then flights, then delay causes.
  PROCEDURE run_load (p_username IN VARCHAR2);

  -- Helpers (public so you can test them in SQL)
  FUNCTION safe_num  (p_text IN VARCHAR2) RETURN NUMBER;
  FUNCTION safe_date (p_text IN VARCHAR2) RETURN DATE;
  FUNCTION valid_time(p_text IN VARCHAR2) RETURN BOOLEAN;
END aerostate_loader;
/

CREATE OR REPLACE PACKAGE BODY aerostate_loader AS

  -- Rows handled per round trip. Bigger batches mean fewer trips between the
  -- PL/SQL and SQL engines, but more memory used.
  c_batch CONSTANT PLS_INTEGER := 10000;

  -- ORA-24381 is what FORALL ... SAVE EXCEPTIONS raises when some rows failed
  e_dml_errors EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_dml_errors, -24381);

  -- Collection types: parallel arrays hold one batch of good rows, because
  -- FORALL needs one array per column.
  TYPE t_vc  IS TABLE OF VARCHAR2(1000) INDEX BY PLS_INTEGER;
  TYPE t_n   IS TABLE OF NUMBER         INDEX BY PLS_INTEGER;
  TYPE t_d   IS TABLE OF DATE           INDEX BY PLS_INTEGER;
  TYPE t_stg IS TABLE OF stg_flights%ROWTYPE;
  TYPE t_set IS TABLE OF NUMBER INDEX BY VARCHAR2(20);

  -- Lookup caches, filled once per run. Searching an in-memory array for each
  -- of 539,747 rows is much faster than running a SELECT for each row.
  g_carriers t_set;   -- carrier_code        -> 1
  g_routes   t_set;   -- origin||'-'||dest   -> route_id

  ------------------------------------------------------------------
  -- Helpers
  ------------------------------------------------------------------
  -- Text -> number. Returns NULL instead of failing, so a bad value becomes a
  -- rejected row (with a reason) rather than stopping the whole load.
  -- The format mask and NLS parameter make '.' the decimal point on any PC.
  FUNCTION safe_num (p_text IN VARCHAR2) RETURN NUMBER IS
  BEGIN
    IF p_text IS NULL THEN RETURN NULL; END IF;
    RETURN TO_NUMBER(TRIM(p_text), '999999990D99',
                     'NLS_NUMERIC_CHARACTERS=''.,''');
  EXCEPTION WHEN OTHERS THEN
    RETURN NULL;
  END safe_num;

  -- Text 'YYYY-MM-DD' -> date, or NULL when it is not a real date (2025-13-45)
  FUNCTION safe_date (p_text IN VARCHAR2) RETURN DATE IS
  BEGIN
    IF p_text IS NULL THEN RETURN NULL; END IF;
    RETURN TO_DATE(p_text, 'YYYY-MM-DD');
  EXCEPTION WHEN OTHERS THEN
    RETURN NULL;
  END safe_date;

  -- A time is valid if it is HHMM from 0000 to 2359. The source file also uses
  -- 2400 for midnight, which we accept here and convert to 0000 in fix_time.
  FUNCTION valid_time (p_text IN VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    RETURN p_text IS NOT NULL
       AND (REGEXP_LIKE(p_text, '^([01][0-9]|2[0-3])[0-5][0-9]$') OR p_text = '2400');
  END valid_time;

  -- Data cleaning decision: '2400' is not a valid clock time, so use '0000'
  FUNCTION fix_time (p_text IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE WHEN p_text = '2400' THEN '0000' ELSE p_text END;
  END fix_time;

  ------------------------------------------------------------------
  -- Step 1: carriers, airports, routes (from staging, only valid codes)
  ------------------------------------------------------------------
  -- Only codes that look valid are inserted (the REGEXP tests), so a garbage
  -- code in a flight row is not turned into a new carrier or airport; that
  -- flight is rejected later instead. NOT EXISTS makes this safe to re-run.
  PROCEDURE load_reference_data IS
  BEGIN
    -- Carriers: names are not in the CSV, so the 14 known BTS names are added
    INSERT INTO carriers (carrier_code, carrier_name)
    SELECT s.code,
           CASE s.code
             WHEN 'AA' THEN 'American Airlines'  WHEN 'AS' THEN 'Alaska Airlines'
             WHEN 'B6' THEN 'JetBlue Airways'    WHEN 'DL' THEN 'Delta Air Lines'
             WHEN 'F9' THEN 'Frontier Airlines'  WHEN 'G4' THEN 'Allegiant Air'
             WHEN 'HA' THEN 'Hawaiian Airlines'  WHEN 'MQ' THEN 'Envoy Air'
             WHEN 'NK' THEN 'Spirit Airlines'    WHEN 'OH' THEN 'PSA Airlines'
             WHEN 'OO' THEN 'SkyWest Airlines'   WHEN 'UA' THEN 'United Air Lines'
             WHEN 'WN' THEN 'Southwest Airlines' WHEN 'YX' THEN 'Republic Airline'
             ELSE s.code
           END
    FROM  (SELECT DISTINCT reporting_airline AS code
           FROM   stg_flights
           WHERE  REGEXP_LIKE(reporting_airline, '^[A-Z0-9]{2,3}$')) s
    WHERE  NOT EXISTS (SELECT 1 FROM carriers c WHERE c.carrier_code = s.code);

    -- Airports: taken from both the origin and the destination columns
    INSERT INTO airports (airport_code, city_name, state_code)
    SELECT a.code, MIN(a.city), MIN(a.st)
    FROM  (SELECT origin AS code, origin_city AS city, origin_state AS st FROM stg_flights
           UNION ALL
           SELECT dest, dest_city, dest_state FROM stg_flights) a
    WHERE  REGEXP_LIKE(a.code, '^[A-Z]{3}$')
    AND    a.city IS NOT NULL
    AND    NOT EXISTS (SELECT 1 FROM airports x WHERE x.airport_code = a.code)
    GROUP  BY a.code;

    -- Routes: one row per origin/destination pair, with its distance
    INSERT INTO routes (origin_code, dest_code, distance_miles)
    SELECT s.origin, s.dest, MAX(safe_num(s.distance))
    FROM   stg_flights s
    WHERE  s.origin <> s.dest
    AND    EXISTS (SELECT 1 FROM airports a WHERE a.airport_code = s.origin)
    AND    EXISTS (SELECT 1 FROM airports a WHERE a.airport_code = s.dest)
    AND    safe_num(s.distance) > 0
    AND    NOT EXISTS (SELECT 1 FROM routes r
                       WHERE r.origin_code = s.origin AND r.dest_code = s.dest)
    GROUP  BY s.origin, s.dest;

    COMMIT;
  END load_reference_data;

  -- Copies carriers and routes into the in-memory arrays used for validation
  PROCEDURE cache_lookups IS
  BEGIN
    g_carriers.DELETE;
    g_routes.DELETE;
    FOR c IN (SELECT carrier_code FROM carriers) LOOP
      g_carriers(c.carrier_code) := 1;
    END LOOP;
    FOR r IN (SELECT route_id, origin_code, dest_code FROM routes) LOOP
      g_routes(r.origin_code || '-' || r.dest_code) := r.route_id;
    END LOOP;
  END cache_lookups;

  ------------------------------------------------------------------
  -- Step 2: flights (BULK COLLECT + FORALL), rejects, report
  ------------------------------------------------------------------
  PROCEDURE load_flights (p_load_id IN NUMBER,
                          p_read OUT NUMBER, p_loaded OUT NUMBER, p_rejected OUT NUMBER) IS
    -- Only staging rows that are not yet loaded or rejected, so the load can be
    -- run again without creating duplicates or repeated rejects.
    CURSOR c_stg IS
      SELECT s.*
      FROM   stg_flights s
      WHERE  NOT EXISTS (SELECT 1 FROM flights f        WHERE f.stg_id = s.stg_id)
      AND    NOT EXISTS (SELECT 1 FROM rejected_rows rr WHERE rr.stg_id = s.stg_id)
      ORDER  BY s.stg_id;

    l_rows t_stg;

    -- good rows (parallel arrays)
    g_n PLS_INTEGER;
    a_carrier t_vc; a_fno t_n;  a_date t_d;  a_route t_n;
    a_crsdep  t_vc; a_dep t_vc; a_crsarr t_vc; a_arr t_vc;
    a_depdel  t_n;  a_arrdel t_n; a_canc t_vc; a_ccode t_vc; a_div t_vc;
    a_note    t_vc; a_stg t_n;

    -- rejected rows
    r_n PLS_INTEGER;
    r_stg t_n; r_code t_vc; r_text t_vc; r_raw t_vc;

    l_dt DATE; l_fn NUMBER; l_dd NUMBER; l_ad NUMBER;
    l_code VARCHAR2(30); l_text VARCHAR2(400); l_note VARCHAR2(100);

    -- Adds one row to the rejected-rows arrays (saved to the table after the batch)
    PROCEDURE add_reject (p_stg NUMBER, p_c VARCHAR2, p_t VARCHAR2, p_raw VARCHAR2) IS
    BEGIN
      r_n := r_n + 1;
      r_stg(r_n)  := p_stg;
      r_code(r_n) := p_c;
      r_text(r_n) := SUBSTR(p_t, 1, 400);
      r_raw(r_n)  := SUBSTR(p_raw, 1, 1000);
    END add_reject;

    -- A delay-cause value is bad if it is present but not a number, or negative
    FUNCTION bad_cause (p_text VARCHAR2) RETURN BOOLEAN IS
    BEGIN
      RETURN p_text IS NOT NULL AND (safe_num(p_text) IS NULL OR safe_num(p_text) < 0);
    END bad_cause;

    -- Short copy of the original row, stored in REJECTED_ROWS for investigation
    FUNCTION raw_of (p stg_flights%ROWTYPE) RETURN VARCHAR2 IS
    BEGIN
      RETURN p.flight_date || '|' || p.reporting_airline || '|' || p.flight_number || '|' ||
             p.origin || '|' || p.dest || '|' || p.crs_dep_time || '|' || p.dep_delay || '|' ||
             p.arr_delay || '|' || p.cancelled;
    END raw_of;

  BEGIN
    p_read := 0; p_loaded := 0; p_rejected := 0;
    OPEN c_stg;
    LOOP
      -- BULK COLLECT reads a whole batch into memory in one step
      FETCH c_stg BULK COLLECT INTO l_rows LIMIT c_batch;
      EXIT WHEN l_rows.COUNT = 0;

      g_n := 0; r_n := 0;
      p_read := p_read + l_rows.COUNT;

      -- Check every row. The FIRST problem found decides the reject reason, so
      -- each bad row gets exactly one clear reason.
      FOR i IN 1 .. l_rows.COUNT LOOP
        l_dt := safe_date(l_rows(i).flight_date);
        l_fn := safe_num(l_rows(i).flight_number);
        l_dd := safe_num(l_rows(i).dep_delay);
        l_ad := safe_num(l_rows(i).arr_delay);
        l_code := NULL; l_text := NULL; l_note := NULL;

        IF l_rows(i).reporting_airline IS NULL
           OR NOT g_carriers.EXISTS(l_rows(i).reporting_airline) THEN
          l_code := 'UNKNOWN_CARRIER';
          l_text := 'Carrier code "' || l_rows(i).reporting_airline || '" is not valid.';
        ELSIF l_rows(i).origin = l_rows(i).dest THEN
          l_code := 'SAME_ORIGIN_DEST';
          l_text := 'Origin and destination are the same airport (' || l_rows(i).origin || ').';
        ELSIF NOT g_routes.EXISTS(l_rows(i).origin || '-' || l_rows(i).dest) THEN
          l_code := 'UNKNOWN_ROUTE';
          l_text := 'Route ' || l_rows(i).origin || '-' || l_rows(i).dest || ' is not valid.';
        ELSIF l_dt IS NULL OR l_dt < DATE '2000-01-01' OR l_dt > SYSDATE THEN
          l_code := 'BAD_DATE';
          l_text := 'Flight date "' || l_rows(i).flight_date || '" is not a valid date in range.';
        ELSIF l_fn IS NULL OR l_fn < 0 OR l_fn <> TRUNC(l_fn) THEN
          l_code := 'BAD_FLIGHT_NUMBER';
          l_text := 'Flight number "' || l_rows(i).flight_number || '" is not a valid number.';
        ELSIF NOT valid_time(l_rows(i).crs_dep_time) OR NOT valid_time(l_rows(i).crs_arr_time)
              OR (l_rows(i).dep_time IS NOT NULL AND NOT valid_time(l_rows(i).dep_time))
              OR (l_rows(i).arr_time IS NOT NULL AND NOT valid_time(l_rows(i).arr_time)) THEN
          l_code := 'BAD_TIME';
          l_text := 'A time value is not in HHMM format.';
        ELSIF (l_rows(i).dep_delay IS NOT NULL AND l_dd IS NULL)
              OR (l_rows(i).arr_delay IS NOT NULL AND l_ad IS NULL) THEN
          l_code := 'BAD_DELAY';
          l_text := 'Delay minutes are not numeric.';
        ELSIF l_rows(i).cancelled NOT IN ('0.00','1.00')
              OR l_rows(i).diverted NOT IN ('0.00','1.00')
              OR l_rows(i).cancelled IS NULL OR l_rows(i).diverted IS NULL THEN
          l_code := 'BAD_FLAG';
          l_text := 'Cancelled/diverted flag must be 0.00 or 1.00.';
        ELSIF l_rows(i).cancelled = '1.00'
              AND (l_rows(i).cancellation_code IS NULL
                   OR l_rows(i).cancellation_code NOT IN ('A','B','C','D')) THEN
          l_code := 'BAD_CANCEL_CODE';
          l_text := 'Cancelled flight has no valid cancellation code (A-D).';
        ELSIF bad_cause(l_rows(i).carrier_delay) OR bad_cause(l_rows(i).weather_delay)
              OR bad_cause(l_rows(i).nas_delay) OR bad_cause(l_rows(i).security_delay)
              OR bad_cause(l_rows(i).late_aircraft_delay) THEN
          l_code := 'BAD_CAUSE';
          l_text := 'A delay-cause value is not a non-negative number.';
        END IF;

        IF l_code IS NOT NULL THEN
          add_reject(l_rows(i).stg_id, l_code, l_text, raw_of(l_rows(i)));
        ELSE
          -- Good row. Two problems are KEPT but remembered in data_note, because the
          -- flights really happened: a cancelled flight with a departure time,
          -- and times written as 2400.
          IF l_rows(i).cancelled = '1.00' AND l_rows(i).dep_time IS NOT NULL THEN
            l_note := 'DEP_TIME_ON_CANCELLED';
          END IF;
          IF '2400' IN (l_rows(i).dep_time, l_rows(i).arr_time,
                        l_rows(i).crs_dep_time, l_rows(i).crs_arr_time) THEN
            l_note := SUBSTR(l_note || CASE WHEN l_note IS NOT NULL THEN ';' END || 'TIME_2400_FIXED', 1, 100);
          END IF;

          g_n := g_n + 1;
          a_carrier(g_n) := l_rows(i).reporting_airline;
          a_fno(g_n)     := l_fn;
          a_date(g_n)    := l_dt;
          a_route(g_n)   := g_routes(l_rows(i).origin || '-' || l_rows(i).dest);
          a_crsdep(g_n)  := fix_time(l_rows(i).crs_dep_time);
          a_dep(g_n)     := fix_time(l_rows(i).dep_time);
          a_crsarr(g_n)  := fix_time(l_rows(i).crs_arr_time);
          a_arr(g_n)     := fix_time(l_rows(i).arr_time);
          a_depdel(g_n)  := l_dd;
          a_arrdel(g_n)  := l_ad;
          a_canc(g_n)    := CASE l_rows(i).cancelled WHEN '1.00' THEN 'Y' ELSE 'N' END;
          a_ccode(g_n)   := CASE WHEN l_rows(i).cancelled = '1.00' THEN l_rows(i).cancellation_code END;
          a_div(g_n)     := CASE l_rows(i).diverted WHEN '1.00' THEN 'Y' ELSE 'N' END;
          a_note(g_n)    := l_note;
          a_stg(g_n)     := l_rows(i).stg_id;
        END IF;
      END LOOP;

      -- Insert the whole batch of good rows with one FORALL. SAVE EXCEPTIONS means
      -- one failing row (for example a duplicate caught by the unique key) does not
      -- cancel the others: it is reported below and the rest are inserted.
      -- The trigger trg_flights_derive fills hour, category and outlier per row.
      IF g_n > 0 THEN
        BEGIN
          FORALL j IN 1 .. g_n SAVE EXCEPTIONS
            INSERT INTO flights
              (carrier_code, flight_number, flight_date, route_id, crs_dep_time, dep_time,
               crs_arr_time, arr_time, dep_delay, arr_delay, cancelled, cancel_code,
               diverted, data_note, stg_id)
            VALUES
              (a_carrier(j), a_fno(j), a_date(j), a_route(j), a_crsdep(j), a_dep(j),
               a_crsarr(j), a_arr(j), a_depdel(j), a_arrdel(j), a_canc(j), a_ccode(j),
               a_div(j), a_note(j), a_stg(j));
          p_loaded := p_loaded + g_n;
        EXCEPTION
          WHEN e_dml_errors THEN
            p_loaded := p_loaded + g_n - SQL%BULK_EXCEPTIONS.COUNT;
            FOR k IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
              add_reject(a_stg(SQL%BULK_EXCEPTIONS(k).ERROR_INDEX),
                         CASE WHEN SQL%BULK_EXCEPTIONS(k).ERROR_CODE = 1
                              THEN 'DUPLICATE_FLIGHT' ELSE 'DB_ERROR' END,
                         SQLERRM(-SQL%BULK_EXCEPTIONS(k).ERROR_CODE),
                         NULL);
            END LOOP;
        END;
      END IF;

      -- Save the rejects of this batch (including those caught by SAVE EXCEPTIONS)
      IF r_n > 0 THEN
        FORALL m IN 1 .. r_n
          INSERT INTO rejected_rows (load_id, stg_id, reason_code, reason_text, raw_line)
          VALUES (p_load_id, r_stg(m), r_code(m), r_text(m), r_raw(m));
        p_rejected := p_rejected + r_n;
      END IF;

      COMMIT;
    END LOOP;
    CLOSE c_stg;
  END load_flights;

  ------------------------------------------------------------------
  -- Step 3: delay causes for flights that have them
  ------------------------------------------------------------------
  -- Delay causes only exist for delayed flights (about 18% of rows). Joining on
  -- stg_id links each cause row to the flight created from that staging row.
  PROCEDURE load_causes IS
  BEGIN
    INSERT INTO flight_delay_causes
      (flight_id, carrier_delay, weather_delay, nas_delay, security_delay, late_aircraft_delay)
    SELECT f.flight_id,
           NVL(safe_num(s.carrier_delay), 0), NVL(safe_num(s.weather_delay), 0),
           NVL(safe_num(s.nas_delay), 0),     NVL(safe_num(s.security_delay), 0),
           NVL(safe_num(s.late_aircraft_delay), 0)
    FROM   stg_flights s
    JOIN   flights f ON f.stg_id = s.stg_id
    WHERE  s.carrier_delay IS NOT NULL
    AND    NOT EXISTS (SELECT 1 FROM flight_delay_causes c WHERE c.flight_id = f.flight_id);
    COMMIT;
  END load_causes;

  ------------------------------------------------------------------
  -- Public: run everything
  ------------------------------------------------------------------
  PROCEDURE run_load (p_username IN VARCHAR2) IS
    l_load_id  load_report.load_id%TYPE;
    l_read     NUMBER; l_loaded NUMBER; l_rejected NUMBER;
  BEGIN
    -- Requirement 4: only an active ADMIN may load data
    aerostate_security.check_access(p_username, 'ADMIN');

    -- Open a report row first so rejects can point to this load run
    INSERT INTO load_report (source_file, run_by)
    VALUES ('flight_delays_2025_01.csv', p_username)
    RETURNING load_id INTO l_load_id;
    COMMIT;

    load_reference_data;
    cache_lookups;
    load_flights(l_load_id, l_read, l_loaded, l_rejected);
    load_causes;

    -- Close the report with the final counts
    UPDATE load_report
    SET    rows_read = l_read, rows_loaded = l_loaded,
           rows_rejected = l_rejected, finished_at = SYSDATE
    WHERE  load_id = l_load_id;
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('=== AeroState load report (load_id ' || l_load_id || ') ===');
    DBMS_OUTPUT.PUT_LINE('Run by       : ' || p_username);
    DBMS_OUTPUT.PUT_LINE('Rows read    : ' || l_read);
    DBMS_OUTPUT.PUT_LINE('Rows loaded  : ' || l_loaded);
    DBMS_OUTPUT.PUT_LINE('Rows rejected: ' || l_rejected);
  END run_load;

END aerostate_loader;
/
SHOW ERRORS
