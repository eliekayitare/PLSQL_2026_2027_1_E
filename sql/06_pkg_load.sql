-- 06_pkg_load.sql  (run in the wildlife connection, with F5)
-- Loads the FAA strikes: CSV -> staging -> clean tables, keeping every rejected row.
-- Uses pkg_ctl from 05_pkg_rules.sql.

CREATE OR REPLACE PACKAGE pkg_load AS
    PROCEDURE run_load;
    PROCEDURE print_report(p_run_id IN NUMBER);
END pkg_load;
/

CREATE OR REPLACE PACKAGE BODY pkg_load AS

    c_batch_size CONSTANT PLS_INTEGER := 1000;   -- rows fetched per BULK COLLECT

    -- Collection types: lists held in memory
    TYPE t_stg_tab    IS TABLE OF stg_strikes%ROWTYPE;
    TYPE t_strike_tab IS TABLE OF strikes%ROWTYPE      INDEX BY PLS_INTEGER;
    TYPE t_part_tab   IS TABLE OF strike_parts%ROWTYPE INDEX BY PLS_INTEGER;
    TYPE t_reject_rec IS RECORD (
        index_nr     load_rejects.index_nr%TYPE,
        reason_code  load_rejects.reason_code%TYPE,
        reason_text  load_rejects.reason_text%TYPE,
        raw_date     load_rejects.raw_date%TYPE,
        raw_airport  load_rejects.raw_airport%TYPE,
        raw_species  load_rejects.raw_species%TYPE,
        raw_height   load_rejects.raw_height%TYPE,
        raw_speed    load_rejects.raw_speed%TYPE);
    TYPE t_reject_tab IS TABLE OF t_reject_rec INDEX BY PLS_INTEGER;
    TYPE t_id_map     IS TABLE OF NUMBER  INDEX BY VARCHAR2(100);
    TYPE t_seen_map   IS TABLE OF BOOLEAN INDEX BY VARCHAR2(20);

    -- Lookups: a name gives its id without a query per row
    g_aircraft  t_id_map;     -- aircraft name -> aircraft_type_id
    g_phase     t_id_map;     -- phase name    -> phase_id
    g_seen      t_seen_map;   -- strike ids already loaded, or already seen in this run

    -- The current batch, cleared every 1,000 rows
    g_strikes   t_strike_tab;
    g_parts     t_part_tab;
    g_rejects   t_reject_tab;

    ------------------------------------------------------------------
    -- Small helpers: turn text into a number or date, or NULL if it is not valid
    ------------------------------------------------------------------
    FUNCTION to_num(p IN VARCHAR2) RETURN NUMBER IS
    BEGIN
        RETURN TO_NUMBER(TRIM(p));
    EXCEPTION
        WHEN VALUE_ERROR THEN RETURN NULL;
    END to_num;

    FUNCTION to_dt(p IN VARCHAR2) RETURN DATE IS
    BEGIN
        RETURN TO_DATE(TRIM(p), 'YYYY-MM-DD HH24:MI:SS');
    EXCEPTION
        WHEN OTHERS THEN RETURN NULL;   -- any bad date text becomes NULL
    END to_dt;

    ------------------------------------------------------------------
    -- Step 2: fill the reference tables from staging (only values not there yet)
    ------------------------------------------------------------------
    PROCEDURE load_reference IS
    BEGIN
        INSERT INTO airports (airport_id, airport_name, state, faa_region)
        SELECT TRIM(s.airport_id), MAX(TRIM(s.airport)), MAX(TRIM(s.state)), MAX(TRIM(s.faaregion))
        FROM   stg_strikes s
        WHERE  TRIM(s.airport_id) IS NOT NULL
        AND    TRIM(s.airport_id) <> 'ZZZZ'
        AND    NOT EXISTS (SELECT 1 FROM airports a WHERE a.airport_id = TRIM(s.airport_id))
        GROUP  BY TRIM(s.airport_id);

        INSERT INTO operators (operator_id, operator_name)
        SELECT TRIM(s.opid), MAX(TRIM(s.operator))
        FROM   stg_strikes s
        WHERE  TRIM(s.opid) IS NOT NULL
        AND    NOT EXISTS (SELECT 1 FROM operators o WHERE o.operator_id = TRIM(s.opid))
        GROUP  BY TRIM(s.opid);

        -- STATS_MODE = the most common value for that aircraft
        INSERT INTO aircraft_types (aircraft_name, ac_class, ac_mass, engine_type, num_engines)
        SELECT TRIM(s.aircraft),
               STATS_MODE(TRIM(s.ac_class)),
               STATS_MODE(TO_NUMBER(TRIM(s.ac_mass))),
               STATS_MODE(TRIM(s.type_eng)),
               STATS_MODE(TO_NUMBER(TRIM(s.num_engs)))
        FROM   stg_strikes s
        WHERE  TRIM(s.aircraft) IS NOT NULL
        AND    NOT EXISTS (SELECT 1 FROM aircraft_types t WHERE t.aircraft_name = TRIM(s.aircraft))
        GROUP  BY TRIM(s.aircraft);

        INSERT INTO species (species_id, species_name, size_class)
        SELECT TRIM(s.species_id), MAX(TRIM(s.species)), STATS_MODE(TRIM(s.bird_size))
        FROM   stg_strikes s
        WHERE  TRIM(s.species_id) IS NOT NULL
        AND    NOT EXISTS (SELECT 1 FROM species p WHERE p.species_id = TRIM(s.species_id))
        GROUP  BY TRIM(s.species_id);

        INSERT INTO flight_phases (phase_name)
        SELECT DISTINCT TRIM(s.phase_of_flight)
        FROM   stg_strikes s
        WHERE  TRIM(s.phase_of_flight) IS NOT NULL
        AND    NOT EXISTS (SELECT 1 FROM flight_phases f WHERE f.phase_name = TRIM(s.phase_of_flight));
    END load_reference;

    ------------------------------------------------------------------
    -- Step 3: load the lookups into memory
    ------------------------------------------------------------------
    PROCEDURE load_lookups IS
    BEGIN
        g_aircraft.DELETE;
        g_phase.DELETE;
        g_seen.DELETE;

        FOR r IN (SELECT aircraft_type_id, aircraft_name FROM aircraft_types) LOOP
            g_aircraft(r.aircraft_name) := r.aircraft_type_id;
        END LOOP;

        FOR r IN (SELECT phase_id, phase_name FROM flight_phases) LOOP
            g_phase(r.phase_name) := r.phase_id;
        END LOOP;

        FOR r IN (SELECT strike_id FROM strikes) LOOP
            g_seen(TO_CHAR(r.strike_id)) := TRUE;
        END LOOP;
    END load_lookups;

    ------------------------------------------------------------------
    -- Check one staging row. Returns NULL if it is good, or a reason code.
    ------------------------------------------------------------------
    FUNCTION check_row(p IN stg_strikes%ROWTYPE, p_text OUT VARCHAR2) RETURN VARCHAR2 IS
        l_date    DATE   := to_dt(p.incident_date);
        l_height  NUMBER := to_num(p.height);
        l_speed   NUMBER := to_num(p.speed);
    BEGIN
        IF g_seen.EXISTS(TRIM(p.index_nr)) THEN
            p_text := 'Strike ' || TRIM(p.index_nr) || ' is already loaded or appears twice in the file';
            RETURN 'DUPLICATE_ID';
        ELSIF l_date IS NULL THEN
            p_text := 'Date "' || p.incident_date || '" is missing or not a valid date';
            RETURN 'BAD_DATE';
        ELSIF l_date > SYSDATE THEN
            p_text := 'Date ' || TO_CHAR(l_date, 'DD-MON-YYYY') || ' is in the future (rule 2)';
            RETURN 'FUTURE_DATE';
        ELSIF TRIM(p.airport_id) IS NULL OR TRIM(p.airport_id) = 'ZZZZ' THEN
            p_text := 'Airport is unknown (code "' || TRIM(p.airport_id) || '"), rule 2 needs a valid airport';
            RETURN 'UNKNOWN_AIRPORT';
        ELSIF TRIM(p.species_id) IS NULL THEN
            p_text := 'Species is missing (rule 2)';
            RETURN 'MISSING_SPECIES';
        ELSIF TRIM(p.aircraft) IS NULL OR NOT g_aircraft.EXISTS(TRIM(p.aircraft)) THEN
            p_text := 'Aircraft is missing (rule 2)';
            RETURN 'MISSING_AIRCRAFT';
        ELSIF TRIM(p.height) IS NOT NULL
              AND (l_height IS NULL OR l_height < 0 OR l_height > pkg_rules.c_max_height_ft) THEN
            p_text := 'Height ' || p.height || ' ft is outside 0 to ' || pkg_rules.c_max_height_ft || ' (rule 3)';
            RETURN 'BAD_HEIGHT';
        ELSIF TRIM(p.speed) IS NOT NULL
              AND (l_speed IS NULL OR l_speed < 0 OR l_speed > pkg_rules.c_max_speed_kts) THEN
            p_text := 'Speed ' || p.speed || ' kts is outside 0 to ' || pkg_rules.c_max_speed_kts || ' (rule 3)';
            RETURN 'BAD_SPEED';
        END IF;
        RETURN NULL;
    END check_row;

    ------------------------------------------------------------------
    -- Add one part to the batch if it was struck, damaged or ingested
    ------------------------------------------------------------------
    PROCEDURE add_part(p_id IN NUMBER, p_code IN VARCHAR2,
                       p_str IN VARCHAR2, p_dam IN VARCHAR2, p_ing IN VARCHAR2 DEFAULT '0') IS
        i PLS_INTEGER;
    BEGIN
        IF TRIM(p_str) = '1' OR TRIM(p_dam) = '1' OR TRIM(p_ing) = '1' THEN
            i := g_parts.COUNT + 1;
            g_parts(i).strike_id    := p_id;
            g_parts(i).part_code    := p_code;
            g_parts(i).was_struck   := CASE WHEN TRIM(p_str) = '1' THEN 'Y' ELSE 'N' END;
            g_parts(i).was_damaged  := CASE WHEN TRIM(p_dam) = '1' THEN 'Y' ELSE 'N' END;
            g_parts(i).was_ingested := CASE WHEN TRIM(p_ing) = '1' THEN 'Y' ELSE 'N' END;
        END IF;
    END add_part;

    ------------------------------------------------------------------
    -- Turn one good staging row into a clean STRIKES row (+ its parts)
    ------------------------------------------------------------------
    PROCEDURE add_strike(p IN stg_strikes%ROWTYPE) IS
        r  strikes%ROWTYPE;
    BEGIN
        r.strike_id        := TO_NUMBER(TRIM(p.index_nr));
        r.strike_date      := to_dt(p.incident_date);
        r.strike_time      := CASE WHEN REGEXP_LIKE(TRIM(p.incident_time), '^[0-9]{2}:[0-9]{2}$')
                                   THEN TRIM(p.incident_time) END;
        r.time_of_day      := CASE WHEN TRIM(p.time_of_day) IN ('Dawn','Day','Dusk','Night')
                                   THEN TRIM(p.time_of_day) END;
        r.airport_id       := TRIM(p.airport_id);
        r.operator_id      := TRIM(p.opid);
        r.aircraft_type_id := g_aircraft(TRIM(p.aircraft));
        r.species_id       := TRIM(p.species_id);
        IF TRIM(p.phase_of_flight) IS NOT NULL AND g_phase.EXISTS(TRIM(p.phase_of_flight)) THEN
            r.phase_id := g_phase(TRIM(p.phase_of_flight));
        END IF;
        r.damage_code      := CASE WHEN TRIM(p.damage_level) IN ('N','M','M?','S','D')
                                   THEN TRIM(p.damage_level) END;
        r.height_ft        := to_num(p.height);
        r.speed_kts        := to_num(p.speed);
        r.distance_nm      := to_num(p.distance);
        r.sky              := SUBSTR(TRIM(p.sky), 1, 20);
        r.precipitation    := SUBSTR(TRIM(p.precipitation), 1, 50);

        -- "2-10" style text becomes two numbers
        CASE TRIM(p.num_struck)
            WHEN '1'             THEN r.num_struck_min := 1;   r.num_struck_max := 1;
            WHEN '2-10'          THEN r.num_struck_min := 2;   r.num_struck_max := 10;
            WHEN '11-100'        THEN r.num_struck_min := 11;  r.num_struck_max := 100;
            WHEN 'More than 100' THEN r.num_struck_min := 101; r.num_struck_max := NULL;
            ELSE NULL;
        END CASE;

        r.cost_repairs     := to_num(p.cost_repairs);
        r.nr_injuries      := to_num(p.nr_injuries);
        r.nr_fatalities    := to_num(p.nr_fatalities);
        r.status           := 'CLOSED';     -- FAA history: already investigated
        r.reported_by      := NULL;         -- not typed in by one of our users
        r.source           := SUBSTR(TRIM(p.source), 1, 40);
        r.created_at       := SYSDATE;

        g_strikes(g_strikes.COUNT + 1) := r;

        add_part(r.strike_id, 'RAD',      p.str_rad,      p.dam_rad);
        add_part(r.strike_id, 'WINDSHLD', p.str_windshld, p.dam_windshld);
        add_part(r.strike_id, 'NOSE',     p.str_nose,     p.dam_nose);
        add_part(r.strike_id, 'ENG1',     p.str_eng1,     p.dam_eng1, p.ing_eng1);
        add_part(r.strike_id, 'ENG2',     p.str_eng2,     p.dam_eng2, p.ing_eng2);
        add_part(r.strike_id, 'ENG3',     p.str_eng3,     p.dam_eng3, p.ing_eng3);
        add_part(r.strike_id, 'ENG4',     p.str_eng4,     p.dam_eng4, p.ing_eng4);
        add_part(r.strike_id, 'PROP',     p.str_prop,     p.dam_prop);
        add_part(r.strike_id, 'WING_ROT', p.str_wing_rot, p.dam_wing_rot);
        add_part(r.strike_id, 'FUSE',     p.str_fuse,     p.dam_fuse);
        add_part(r.strike_id, 'LG',       p.str_lg,       p.dam_lg);
        add_part(r.strike_id, 'TAIL',     p.str_tail,     p.dam_tail);
        add_part(r.strike_id, 'LGHTS',    p.str_lghts,    p.dam_lghts);
        add_part(r.strike_id, 'OTHER',    p.str_other,    p.dam_other);
    END add_strike;

    ------------------------------------------------------------------
    -- Add one bad row to the reject batch
    ------------------------------------------------------------------
    PROCEDURE add_reject(p IN stg_strikes%ROWTYPE, p_reason IN VARCHAR2, p_text IN VARCHAR2) IS
        i PLS_INTEGER := g_rejects.COUNT + 1;
    BEGIN
        g_rejects(i).index_nr    := TRIM(p.index_nr);
        g_rejects(i).reason_code := p_reason;
        g_rejects(i).reason_text := SUBSTR(p_text, 1, 200);
        g_rejects(i).raw_date    := p.incident_date;
        g_rejects(i).raw_airport := p.airport_id;
        g_rejects(i).raw_species := p.species;
        g_rejects(i).raw_height  := p.height;
        g_rejects(i).raw_speed   := p.speed;
    END add_reject;

    ------------------------------------------------------------------
    -- Step 5: strike totals per airport, and rule 6 (HIGH_RISK flag)
    ------------------------------------------------------------------
    PROCEDURE refresh_airport_totals IS
    BEGIN
        UPDATE airports a
        SET    strike_count = (SELECT COUNT(*) FROM strikes s WHERE s.airport_id = a.airport_id);

        UPDATE airports
        SET    risk_flag = CASE WHEN strike_count > pkg_rules.c_high_risk_strikes
                                THEN 'HIGH_RISK' ELSE 'NORMAL' END;
    END refresh_airport_totals;

    ------------------------------------------------------------------
    -- The main procedure
    ------------------------------------------------------------------
    PROCEDURE run_load IS
        CURSOR c_stg IS
            SELECT * FROM stg_strikes ORDER BY TO_NUMBER(index_nr);

        l_rows      t_stg_tab;
        l_run_id    load_runs.run_id%TYPE;
        l_reason    load_rejects.reason_code%TYPE;
        l_text      VARCHAR2(400);
        l_read      PLS_INTEGER := 0;
        l_loaded    PLS_INTEGER := 0;
        l_rejected  PLS_INTEGER := 0;
    BEGIN
        -- Tell the triggers a bulk load is running (they skip per-row work; step 5 does it in bulk)
        pkg_ctl.g_bulk_load := TRUE;

        -- Numbers in the file use a dot for decimals, whatever the PC's language is
        EXECUTE IMMEDIATE 'ALTER SESSION SET NLS_NUMERIC_CHARACTERS = ''.,''';

        -- Step 1: empty staging, open a load run, copy the CSV into staging
        EXECUTE IMMEDIATE 'TRUNCATE TABLE stg_strikes';
        INSERT INTO load_runs (status) VALUES ('RUNNING') RETURNING run_id INTO l_run_id;
        COMMIT;   -- keep the run row even if the load fails later
        INSERT INTO stg_strikes SELECT * FROM ext_strikes;

        -- Steps 2 and 3
        load_reference;
        load_lookups;

        -- Step 4: read staging 1,000 rows at a time, check, and save in bulk
        OPEN c_stg;
        LOOP
            FETCH c_stg BULK COLLECT INTO l_rows LIMIT c_batch_size;
            EXIT WHEN l_rows.COUNT = 0;

            g_strikes.DELETE;
            g_parts.DELETE;
            g_rejects.DELETE;

            FOR i IN 1 .. l_rows.COUNT LOOP
                l_reason := check_row(l_rows(i), l_text);
                IF l_reason IS NULL THEN
                    add_strike(l_rows(i));
                ELSE
                    add_reject(l_rows(i), l_reason, l_text);
                END IF;
                g_seen(TRIM(l_rows(i).index_nr)) := TRUE;
            END LOOP;

            FORALL i IN 1 .. g_strikes.COUNT
                INSERT INTO strikes VALUES g_strikes(i);

            FORALL i IN 1 .. g_parts.COUNT
                INSERT INTO strike_parts VALUES g_parts(i);

            FORALL i IN 1 .. g_rejects.COUNT
                INSERT INTO load_rejects (run_id, index_nr, reason_code, reason_text,
                                          raw_date, raw_airport, raw_species, raw_height, raw_speed)
                VALUES (l_run_id, g_rejects(i).index_nr, g_rejects(i).reason_code, g_rejects(i).reason_text,
                        g_rejects(i).raw_date, g_rejects(i).raw_airport, g_rejects(i).raw_species,
                        g_rejects(i).raw_height, g_rejects(i).raw_speed);

            l_read     := l_read     + l_rows.COUNT;
            l_loaded   := l_loaded   + g_strikes.COUNT;
            l_rejected := l_rejected + g_rejects.COUNT;
        END LOOP;
        CLOSE c_stg;

        -- Step 5
        refresh_airport_totals;

        UPDATE load_runs
        SET    finished_at = SYSTIMESTAMP, rows_read = l_read, rows_loaded = l_loaded,
               rows_rejected = l_rejected, status = 'DONE'
        WHERE  run_id = l_run_id;
        COMMIT;
        pkg_ctl.g_bulk_load := FALSE;

        print_report(l_run_id);
    EXCEPTION
        WHEN OTHERS THEN
            pkg_ctl.g_bulk_load := FALSE;
            IF c_stg%ISOPEN THEN CLOSE c_stg; END IF;
            ROLLBACK;
            UPDATE load_runs SET status = 'FAILED', finished_at = SYSTIMESTAMP WHERE run_id = l_run_id;
            COMMIT;
            RAISE_APPLICATION_ERROR(-20090, 'Load run ' || l_run_id || ' failed: ' || SQLERRM);
    END run_load;

    ------------------------------------------------------------------
    -- The load report (demo step 5)
    ------------------------------------------------------------------
    PROCEDURE print_report(p_run_id IN NUMBER) IS
        r  load_runs%ROWTYPE;
        CURSOR c_reasons IS
            SELECT reason_code, COUNT(*) AS cnt
            FROM   load_rejects
            WHERE  run_id = p_run_id
            GROUP  BY reason_code
            ORDER  BY cnt DESC;
    BEGIN
        SELECT * INTO r FROM load_runs WHERE run_id = p_run_id;

        DBMS_OUTPUT.PUT_LINE('Load run ' || r.run_id || ' started ' || TO_CHAR(r.started_at, 'DD-MON-YYYY HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE(RPAD('Rows read from staging ', 34, '.') || LPAD(TO_CHAR(r.rows_read,     '999,999'), 9));
        DBMS_OUTPUT.PUT_LINE(RPAD('Rows loaded into STRIKES ', 34, '.') || LPAD(TO_CHAR(r.rows_loaded,   '999,999'), 9));
        DBMS_OUTPUT.PUT_LINE(RPAD('Rows rejected ', 34, '.')            || LPAD(TO_CHAR(r.rows_rejected, '999,999'), 9));
        DBMS_OUTPUT.PUT_LINE('Rejected by reason:');
        FOR x IN c_reasons LOOP
            DBMS_OUTPUT.PUT_LINE('  ' || RPAD(x.reason_code || ' ', 32, '.') || LPAD(TO_CHAR(x.cnt, '999,999'), 9));
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Status ' || r.status || ', took '
            || ROUND((CAST(r.finished_at AS DATE) - CAST(r.started_at AS DATE)) * 86400)
            || ' s (BULK COLLECT LIMIT ' || c_batch_size || ', FORALL)');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20091, 'Load run ' || p_run_id || ' does not exist.');
    END print_report;

END pkg_load;
/

-- How to run it:
-- SET SERVEROUTPUT ON
-- EXEC pkg_load.run_load;
