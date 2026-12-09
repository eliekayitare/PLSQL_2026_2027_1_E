-- =====================================================================
-- 06_pkg_etl.sql  (run as RSAMS)
-- BIG DATA PIPELINE:  CSV --(external tables)--> EXT_*  --(stage)--> STG_*
--                     --(BULK COLLECT + validate + FORALL SAVE EXCEPTIONS)-->
--                     COLLISIONS / VEHICLES / CASUALTIES
-- Every bad row is written to ETL_REJECTS with a reason (Rule 7):
--   REJECTED : row not loaded (missing key, duplicate, orphan, invalid value)
--   CLEANED  : row loaded, an implausible value was replaced by NULL
--   FLAGGED  : row loaded unchanged but is a statistical outlier to review
-- DfT code -1 ("data missing or out of range") becomes NULL: counted in
-- ETL_RUNS.rows_cleaned, not logged row by row.
-- Only a logged-in, active DATA_OFFICER can run it (Rules 5, 6).
-- =====================================================================

CREATE OR REPLACE PACKAGE pkg_etl AS
  c_batch_size CONSTANT PLS_INTEGER := 5000;

  PROCEDURE stage_all;                         -- EXT_* -> STG_*
  FUNCTION  load_collisions RETURN NUMBER;     -- returns run_id
  FUNCTION  load_vehicles   RETURN NUMBER;
  FUNCTION  load_casualties RETURN NUMBER;
  PROCEDURE run_full_load (p_stage IN BOOLEAN DEFAULT TRUE);
  PROCEDURE print_run_summary (p_run_id IN NUMBER);
END pkg_etl;
/

CREATE OR REPLACE PACKAGE BODY pkg_etl AS

  TYPE t_flag_set IS TABLE OF BOOLEAN INDEX BY VARCHAR2(40);

  TYPE t_reject IS RECORD (
    source_line  NUMBER,
    source_key   VARCHAR2(60),
    action_taken VARCHAR2(10),
    reason_code  VARCHAR2(40),
    reason_text  VARCHAR2(400),
    raw_record   VARCHAR2(4000));
  TYPE t_reject_tab IS TABLE OF t_reject INDEX BY PLS_INTEGER;

  g_rejects   t_reject_tab;
  g_cleaned   NUMBER := 0;

  -- ------------------------------------------------------------------
  -- helpers (functions)
  -- ------------------------------------------------------------------
  FUNCTION to_num (p_value IN VARCHAR2) RETURN NUMBER IS
  BEGIN
    IF p_value IS NULL OR TRIM(p_value) IN ('', 'NULL') THEN RETURN NULL; END IF;
    RETURN TO_NUMBER(TRIM(p_value));
  END to_num;

  -- DfT code: -1 means missing -> NULL (counted as a cleaned value)
  FUNCTION to_code (p_value IN VARCHAR2) RETURN NUMBER IS
    l_n NUMBER := to_num(p_value);
  BEGIN
    IF l_n = -1 THEN
      g_cleaned := g_cleaned + 1;
      RETURN NULL;
    END IF;
    RETURN l_n;
  END to_code;

  PROCEDURE add_reject (p_line NUMBER, p_key VARCHAR2, p_action VARCHAR2,
                        p_code VARCHAR2, p_text VARCHAR2, p_raw VARCHAR2) IS
    i PLS_INTEGER := g_rejects.COUNT + 1;
  BEGIN
    g_rejects(i).source_line  := p_line;
    g_rejects(i).source_key   := SUBSTR(p_key, 1, 60);
    g_rejects(i).action_taken := p_action;
    g_rejects(i).reason_code  := p_code;
    g_rejects(i).reason_text  := SUBSTR(p_text, 1, 400);
    g_rejects(i).raw_record   := SUBSTR(p_raw, 1, 4000);
  END add_reject;

  PROCEDURE flush_rejects (p_run_id NUMBER, p_source VARCHAR2) IS
  BEGIN
    IF g_rejects.COUNT = 0 THEN RETURN; END IF;
    FORALL i IN 1 .. g_rejects.COUNT
      INSERT INTO etl_rejects (run_id, source_table, source_line, source_key, action_taken,
                               reason_code, reason_text, raw_record)
      VALUES (p_run_id, p_source, g_rejects(i).source_line, g_rejects(i).source_key,
              g_rejects(i).action_taken, g_rejects(i).reason_code, g_rejects(i).reason_text,
              g_rejects(i).raw_record);
    g_rejects.DELETE;
  END flush_rejects;

  -- load the distinct values of one column into a lookup set
  PROCEDURE load_set (p_sql IN VARCHAR2, p_set IN OUT NOCOPY t_flag_set) IS
    TYPE t_vals IS TABLE OF VARCHAR2(40);
    l_vals t_vals;
  BEGIN
    p_set.DELETE;
    EXECUTE IMMEDIATE p_sql BULK COLLECT INTO l_vals;
    FOR i IN 1 .. l_vals.COUNT LOOP
      p_set(l_vals(i)) := TRUE;
    END LOOP;
  END load_set;

  FUNCTION code_ok (p_code IN NUMBER, p_set IN t_flag_set) RETURN BOOLEAN IS
  BEGIN
    RETURN p_code IS NULL OR p_set.EXISTS(TO_CHAR(p_code));
  END code_ok;

  FUNCTION start_run (p_source VARCHAR2) RETURN NUMBER IS
    l_id NUMBER;
  BEGIN
    INSERT INTO etl_runs (source_table, run_by) VALUES (p_source, pkg_security.current_username)
    RETURNING run_id INTO l_id;
    COMMIT;
    RETURN l_id;
  END start_run;

  PROCEDURE finish_run (p_run_id NUMBER, p_read NUMBER, p_loaded NUMBER) IS
    l_rej NUMBER;
    l_src etl_runs.source_table%TYPE;
  BEGIN
    SELECT COUNT(*) INTO l_rej FROM etl_rejects WHERE run_id = p_run_id AND action_taken = 'REJECTED';
    SELECT source_table INTO l_src FROM etl_runs WHERE run_id = p_run_id;
    UPDATE etl_runs
       SET finished_at = SYSTIMESTAMP, rows_read = p_read, rows_loaded = p_loaded,
           rows_rejected = l_rej, rows_cleaned = g_cleaned, status = 'COMPLETED'
     WHERE run_id = p_run_id;
    pkg_security.audit_event('ETL_LOAD', l_src,
                             'RUN ' || p_run_id, NULL,
                             'read=' || p_read || '; loaded=' || p_loaded || '; rejected=' || l_rej ||
                             '; missing codes cleaned=' || g_cleaned,
                             'Bulk load via PKG_ETL (row-level audit suppressed during bulk load)');
    COMMIT;
  END finish_run;

  PROCEDURE fail_run (p_run_id NUMBER, p_error VARCHAR2) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    UPDATE etl_runs SET status = 'FAILED', finished_at = SYSTIMESTAMP WHERE run_id = p_run_id;
    INSERT INTO audit_log (actor, actor_role, action, object_name, object_key, details)
    VALUES (NVL(pkg_security.current_username, USER), pkg_security.current_role,
            'ETL_FAILED', 'ETL_RUNS', 'RUN ' || p_run_id, SUBSTR(p_error, 1, 1000));
    COMMIT;
  END fail_run;

  -- ------------------------------------------------------------------
  -- STAGE: external tables -> staging tables
  -- ------------------------------------------------------------------
  PROCEDURE stage_all IS
    l_n NUMBER;
  BEGIN
    pkg_security.require_role('DATA_OFFICER');
    EXECUTE IMMEDIATE 'TRUNCATE TABLE stg_collisions';
    EXECUTE IMMEDIATE 'TRUNCATE TABLE stg_vehicles';
    EXECUTE IMMEDIATE 'TRUNCATE TABLE stg_casualties';

    INSERT /*+ APPEND */ INTO stg_collisions SELECT ROWNUM + 1, e.* FROM ext_collisions e;
    l_n := SQL%ROWCOUNT; COMMIT;
    DBMS_OUTPUT.PUT_LINE('Staged collisions : ' || TO_CHAR(l_n, '999,999,990'));
    INSERT /*+ APPEND */ INTO stg_vehicles SELECT ROWNUM + 1, e.* FROM ext_vehicles e;
    l_n := SQL%ROWCOUNT; COMMIT;
    DBMS_OUTPUT.PUT_LINE('Staged vehicles   : ' || TO_CHAR(l_n, '999,999,990'));
    INSERT /*+ APPEND */ INTO stg_casualties SELECT ROWNUM + 1, e.* FROM ext_casualties e;
    l_n := SQL%ROWCOUNT; COMMIT;
    DBMS_OUTPUT.PUT_LINE('Staged casualties : ' || TO_CHAR(l_n, '999,999,990'));
    pkg_security.audit_event('STAGE_DATA', 'STG_TABLES', NULL, NULL, NULL,
                             'External CSV files copied into staging tables', TRUE);
  END stage_all;

  -- ------------------------------------------------------------------
  -- COLLISIONS
  -- ------------------------------------------------------------------
  FUNCTION load_collisions RETURN NUMBER IS
    CURSOR c_stg IS SELECT * FROM stg_collisions ORDER BY stg_line;
    TYPE t_stg  IS TABLE OF stg_collisions%ROWTYPE;
    TYPE t_good IS TABLE OF collisions%ROWTYPE INDEX BY PLS_INTEGER;
    TYPE t_line IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    l_stg     t_stg;
    l_good    t_good;
    l_line    t_line;
    l_rec     collisions%ROWTYPE;
    l_empty   collisions%ROWTYPE;
    l_seen    t_flag_set;
    s_force   t_flag_set; s_la t_flag_set; s_sev t_flag_set; s_road t_flag_set;
    s_light   t_flag_set; s_weather t_flag_set; s_surface t_flag_set;
    l_run_id  NUMBER;
    l_read    NUMBER := 0;
    l_loaded  NUMBER := 0;
    n         PLS_INTEGER;
    l_raw     VARCHAR2(4000);
    l_reason  VARCHAR2(40);
    l_text    VARCHAR2(400);
    e_bulk    EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_bulk, -24381);
  BEGIN
    pkg_security.require_role('DATA_OFFICER');
    l_run_id := start_run('COLLISIONS');
    g_cleaned := 0; g_rejects.DELETE;

    load_set('SELECT collision_index FROM collisions', l_seen);
    load_set('SELECT TO_CHAR(police_force_code) FROM police_forces', s_force);
    load_set('SELECT la_code FROM local_authorities', s_la);
    load_set('SELECT TO_CHAR(severity_code) FROM severity_levels', s_sev);
    load_set('SELECT TO_CHAR(road_type_code) FROM road_types', s_road);
    load_set('SELECT TO_CHAR(light_code) FROM light_conditions', s_light);
    load_set('SELECT TO_CHAR(weather_code) FROM weather_conditions', s_weather);
    load_set('SELECT TO_CHAR(surface_code) FROM road_surfaces', s_surface);

    pkg_security.g_bulk_load := TRUE;
    OPEN c_stg;
    LOOP
      FETCH c_stg BULK COLLECT INTO l_stg LIMIT c_batch_size;
      EXIT WHEN l_stg.COUNT = 0;
      l_good.DELETE; l_line.DELETE; n := 0;

      FOR i IN 1 .. l_stg.COUNT LOOP
        l_read := l_read + 1;
        l_reason := NULL; l_text := NULL;
        l_raw := l_stg(i).collision_index || ',' || l_stg(i).date_txt || ',' || l_stg(i).time_txt || ',' ||
                 l_stg(i).police_force || ',' || l_stg(i).local_authority_ons_district || ',' ||
                 l_stg(i).latitude || ',' || l_stg(i).longitude || ',' || l_stg(i).collision_severity || ',' ||
                 l_stg(i).speed_limit || ',' || l_stg(i).road_type || ',' || l_stg(i).light_conditions || ',' ||
                 l_stg(i).weather_conditions || ',' || l_stg(i).road_surface_conditions || ',' ||
                 l_stg(i).number_of_vehicles || ',' || l_stg(i).number_of_casualties;
        l_rec := l_empty;
        BEGIN
          l_rec.collision_index := TRIM(l_stg(i).collision_index);
          IF l_rec.collision_index IS NULL THEN
            l_reason := 'MISSING_KEY'; l_text := 'collision_index is empty (Rule 1).';
          ELSIF l_seen.EXISTS(l_rec.collision_index) THEN
            l_reason := 'DUPLICATE_KEY'; l_text := 'collision_index ' || l_rec.collision_index || ' already loaded (Rule 1).';
          END IF;

          IF l_reason IS NULL THEN
            l_rec.collision_ref_no  := TRIM(l_stg(i).collision_ref_no);
            l_rec.collision_year    := to_num(l_stg(i).collision_year);
            BEGIN
              l_rec.collision_date := TO_DATE(TRIM(l_stg(i).date_txt), 'DD/MM/YYYY');
            EXCEPTION WHEN OTHERS THEN
              l_reason := 'INVALID_DATE'; l_text := 'Date "' || l_stg(i).date_txt || '" is not DD/MM/YYYY.';
            END;
          END IF;
          IF l_reason IS NULL AND l_rec.collision_date > SYSDATE THEN
            l_reason := 'FUTURE_DATE'; l_text := 'Collision date is in the future.';
          END IF;

          IF l_reason IS NULL THEN
            l_rec.latitude  := to_num(l_stg(i).latitude);
            l_rec.longitude := to_num(l_stg(i).longitude);
            IF l_rec.latitude IS NULL OR l_rec.longitude IS NULL THEN
              l_reason := 'MISSING_LOCATION';
              l_text := 'Latitude/longitude missing: collision cannot be placed on the map or in a risk area.';
            ELSIF l_rec.latitude NOT BETWEEN 49 AND 61 OR l_rec.longitude NOT BETWEEN -9 AND 3 THEN
              l_reason := 'LOCATION_OUT_OF_RANGE'; l_text := 'Coordinates outside Great Britain.';
            END IF;
          END IF;

          IF l_reason IS NULL THEN
            l_rec.severity_code     := to_code(l_stg(i).collision_severity);
            l_rec.police_force_code := to_code(l_stg(i).police_force);
            l_rec.la_code           := NULLIF(TRIM(l_stg(i).local_authority_ons_district), '-1');
            l_rec.road_type_code    := to_code(l_stg(i).road_type);
            l_rec.light_code        := to_code(l_stg(i).light_conditions);
            l_rec.weather_code      := to_code(l_stg(i).weather_conditions);
            l_rec.surface_code      := to_code(l_stg(i).road_surface_conditions);
            IF l_rec.severity_code IS NULL OR NOT code_ok(l_rec.severity_code, s_sev) THEN
              l_reason := 'INVALID_SEVERITY'; l_text := 'Severity "' || l_stg(i).collision_severity || '" is not 1/2/3.';
            ELSIF l_rec.police_force_code IS NULL OR NOT code_ok(l_rec.police_force_code, s_force) THEN
              l_reason := 'UNKNOWN_POLICE_FORCE'; l_text := 'Police force code "' || l_stg(i).police_force || '" not in lookup.';
            ELSIF l_rec.la_code IS NOT NULL AND NOT s_la.EXISTS(l_rec.la_code) THEN
              l_reason := 'UNKNOWN_LOCAL_AUTHORITY'; l_text := 'Local authority "' || l_rec.la_code || '" not in lookup.';
            ELSIF NOT code_ok(l_rec.road_type_code, s_road) OR NOT code_ok(l_rec.light_code, s_light)
               OR NOT code_ok(l_rec.weather_code, s_weather) OR NOT code_ok(l_rec.surface_code, s_surface) THEN
              l_reason := 'UNKNOWN_CONDITION_CODE'; l_text := 'Road type / light / weather / surface code not in lookup.';
            END IF;
          END IF;

          IF l_reason IS NULL THEN
            l_rec.collision_time       := TRIM(l_stg(i).time_txt);
            IF NOT REGEXP_LIKE(NVL(l_rec.collision_time, 'x'), '^([01][0-9]|2[0-3]):[0-5][0-9]$') THEN
              IF l_rec.collision_time IS NOT NULL THEN
                add_reject(l_stg(i).stg_line, l_rec.collision_index, 'CLEANED', 'INVALID_TIME',
                           'Time "' || l_rec.collision_time || '" invalid, stored as NULL.', l_raw);
              END IF;
              l_rec.collision_time := NULL;
            END IF;
            l_rec.easting_osgr         := to_num(l_stg(i).location_easting_osgr);
            l_rec.northing_osgr        := to_num(l_stg(i).location_northing_osgr);
            l_rec.number_of_vehicles   := to_num(l_stg(i).number_of_vehicles);
            l_rec.number_of_casualties := to_num(l_stg(i).number_of_casualties);
            l_rec.first_road_class     := to_code(l_stg(i).first_road_class);
            l_rec.first_road_number    := to_code(l_stg(i).first_road_number);
            l_rec.second_road_class    := to_code(l_stg(i).second_road_class);
            l_rec.speed_limit          := to_code(l_stg(i).speed_limit);
            l_rec.junction_detail      := to_code(l_stg(i).junction_detail);
            l_rec.junction_control     := to_code(l_stg(i).junction_control);
            l_rec.pedestrian_crossing  := to_code(l_stg(i).pedestrian_crossing);
            l_rec.special_conditions   := to_code(l_stg(i).special_conditions_at_site);
            l_rec.carriageway_hazards  := to_code(l_stg(i).carriageway_hazards);
            l_rec.urban_rural          := to_code(l_stg(i).urban_or_rural_area);
            l_rec.police_attended      := to_code(l_stg(i).did_police_officer_attend_scene_of_accident);
            l_rec.trunk_road_flag      := to_code(l_stg(i).trunk_road_flag);
            l_rec.lsoa_code            := NULLIF(TRIM(l_stg(i).lsoa_of_accident_location), '-1');
            l_rec.is_verified          := 'N';

            IF l_rec.speed_limit IS NOT NULL AND l_rec.speed_limit NOT IN (20,30,40,50,60,70) THEN
              add_reject(l_stg(i).stg_line, l_rec.collision_index, 'CLEANED', 'INVALID_SPEED_LIMIT',
                         'Speed limit ' || l_rec.speed_limit || ' is not a UK limit, stored as NULL.', l_raw);
              l_rec.speed_limit := NULL;
            END IF;
            IF NVL(l_rec.number_of_vehicles, 0) < 1 OR NVL(l_rec.number_of_casualties, 0) < 1 THEN
              l_reason := 'INVALID_COUNT'; l_text := 'A reported collision needs at least 1 vehicle and 1 casualty.';
            ELSIF l_rec.number_of_casualties > 20 THEN
              add_reject(l_stg(i).stg_line, l_rec.collision_index, 'FLAGGED', 'OUTLIER_CASUALTIES',
                         l_rec.number_of_casualties || ' casualties in one collision (> 20). Kept, please verify.', l_raw);
            END IF;
          END IF;
        EXCEPTION
          WHEN VALUE_ERROR OR INVALID_NUMBER THEN
            l_reason := 'INVALID_NUMBER'; l_text := 'A numeric field contains text: ' || SQLERRM;
        END;

        IF l_reason IS NOT NULL THEN
          add_reject(l_stg(i).stg_line, l_rec.collision_index, 'REJECTED', l_reason, l_text, l_raw);
        ELSE
          n := n + 1;
          l_good(n) := l_rec;
          l_line(n) := l_stg(i).stg_line;
          l_seen(l_rec.collision_index) := TRUE;
        END IF;
      END LOOP;

      -- bulk insert the clean rows; any remaining constraint error is caught per row
      BEGIN
        FORALL i IN 1 .. n SAVE EXCEPTIONS
          INSERT INTO collisions VALUES l_good(i);
        l_loaded := l_loaded + n;
      EXCEPTION
        WHEN e_bulk THEN
          l_loaded := l_loaded + n - SQL%BULK_EXCEPTIONS.COUNT;
          FOR j IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
            add_reject(l_line(SQL%BULK_EXCEPTIONS(j).ERROR_INDEX),
                       l_good(SQL%BULK_EXCEPTIONS(j).ERROR_INDEX).collision_index,
                       'REJECTED', 'DB_CONSTRAINT', SQLERRM(-SQL%BULK_EXCEPTIONS(j).ERROR_CODE), NULL);
          END LOOP;
      END;
      flush_rejects(l_run_id, 'COLLISIONS');
      COMMIT;
    END LOOP;
    CLOSE c_stg;
    pkg_security.g_bulk_load := FALSE;
    finish_run(l_run_id, l_read, l_loaded);
    RETURN l_run_id;
  EXCEPTION
    WHEN OTHERS THEN
      pkg_security.g_bulk_load := FALSE;
      IF c_stg%ISOPEN THEN CLOSE c_stg; END IF;
      IF l_run_id IS NOT NULL THEN ROLLBACK; fail_run(l_run_id, SQLERRM); END IF;
      RAISE;
  END load_collisions;

  -- ------------------------------------------------------------------
  -- VEHICLES
  -- ------------------------------------------------------------------
  FUNCTION load_vehicles RETURN NUMBER IS
    CURSOR c_stg IS SELECT * FROM stg_vehicles ORDER BY stg_line;
    TYPE t_stg  IS TABLE OF stg_vehicles%ROWTYPE;
    TYPE t_good IS TABLE OF vehicles%ROWTYPE INDEX BY PLS_INTEGER;
    TYPE t_line IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    l_stg     t_stg;
    l_good    t_good;
    l_line    t_line;
    l_rec     vehicles%ROWTYPE;
    l_empty   vehicles%ROWTYPE;
    l_parent  t_flag_set;      -- collisions in production
    l_seen    t_flag_set;      -- collision/vehicle_ref already loaded
    s_vtype   t_flag_set;
    l_key     VARCHAR2(40);
    l_run_id  NUMBER;
    l_read    NUMBER := 0;
    l_loaded  NUMBER := 0;
    n         PLS_INTEGER;
    l_raw     VARCHAR2(4000);
    l_reason  VARCHAR2(40);
    l_text    VARCHAR2(400);
    e_bulk    EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_bulk, -24381);
  BEGIN
    pkg_security.require_role('DATA_OFFICER');
    l_run_id := start_run('VEHICLES');
    g_cleaned := 0; g_rejects.DELETE;
    load_set('SELECT collision_index FROM collisions', l_parent);
    load_set('SELECT collision_index || ''/'' || vehicle_reference FROM vehicles', l_seen);
    load_set('SELECT TO_CHAR(vehicle_type_code) FROM vehicle_types', s_vtype);

    pkg_security.g_bulk_load := TRUE;
    OPEN c_stg;
    LOOP
      FETCH c_stg BULK COLLECT INTO l_stg LIMIT c_batch_size;
      EXIT WHEN l_stg.COUNT = 0;
      l_good.DELETE; l_line.DELETE; n := 0;

      FOR i IN 1 .. l_stg.COUNT LOOP
        l_read := l_read + 1;
        l_reason := NULL; l_text := NULL;
        l_rec := l_empty;
        l_raw := l_stg(i).collision_index || ',' || l_stg(i).vehicle_reference || ',' || l_stg(i).vehicle_type || ',' ||
                 l_stg(i).sex_of_driver || ',' || l_stg(i).age_of_driver || ',' || l_stg(i).engine_capacity_cc || ',' ||
                 l_stg(i).vehicle_manoeuvre || ',' || l_stg(i).generic_make_model;
        BEGIN
          l_rec.collision_index   := TRIM(l_stg(i).collision_index);
          l_rec.vehicle_reference := to_num(l_stg(i).vehicle_reference);
          l_key := l_rec.collision_index || '/' || l_rec.vehicle_reference;

          IF l_rec.collision_index IS NULL OR l_rec.vehicle_reference IS NULL THEN
            l_reason := 'MISSING_KEY'; l_text := 'collision_index or vehicle_reference is empty.';
          ELSIF NOT l_parent.EXISTS(l_rec.collision_index) THEN
            l_reason := 'ORPHAN_VEHICLE'; l_text := 'Collision ' || l_rec.collision_index || ' does not exist / was rejected (Rule 2).';
          ELSIF l_seen.EXISTS(l_key) THEN
            l_reason := 'DUPLICATE_VEHICLE_REF'; l_text := 'Vehicle reference ' || l_rec.vehicle_reference ||
                        ' already used in collision ' || l_rec.collision_index || ' (Rule 4).';
          END IF;

          IF l_reason IS NULL THEN
            l_rec.vehicle_type_code := to_code(l_stg(i).vehicle_type);
            IF NOT code_ok(l_rec.vehicle_type_code, s_vtype) THEN
              l_reason := 'UNKNOWN_VEHICLE_TYPE'; l_text := 'Vehicle type "' || l_stg(i).vehicle_type || '" not in lookup.';
            END IF;
          END IF;

          IF l_reason IS NULL THEN
            l_rec.towing_articulation  := to_code(l_stg(i).towing_and_articulation);
            l_rec.vehicle_manoeuvre    := to_code(l_stg(i).vehicle_manoeuvre);
            l_rec.junction_location    := to_code(l_stg(i).junction_location);
            l_rec.skidding_overturning := to_code(l_stg(i).skidding_and_overturning);
            l_rec.hit_object_in_cway   := to_code(l_stg(i).hit_object_in_carriageway);
            l_rec.vehicle_leaving_cway := to_code(l_stg(i).vehicle_leaving_carriageway);
            l_rec.hit_object_off_cway  := to_code(l_stg(i).hit_object_off_carriageway);
            l_rec.first_point_impact   := to_code(l_stg(i).first_point_of_impact);
            l_rec.journey_purpose      := to_code(l_stg(i).journey_purpose_of_driver);
            l_rec.sex_of_driver        := to_code(l_stg(i).sex_of_driver);
            l_rec.age_of_driver        := to_code(l_stg(i).age_of_driver);
            l_rec.age_band_of_driver   := to_code(l_stg(i).age_band_of_driver);
            l_rec.engine_capacity_cc   := to_code(l_stg(i).engine_capacity_cc);
            l_rec.propulsion_code      := to_code(l_stg(i).propulsion_code);
            l_rec.generic_make_model   := NULLIF(TRIM(l_stg(i).generic_make_model), '-1');
            l_rec.driver_imd_decile    := to_code(l_stg(i).driver_imd_decile);
            l_rec.escooter_flag        := to_code(l_stg(i).escooter_flag);

            -- outliers -> cleaned to NULL, row kept
            IF l_rec.age_of_driver IS NOT NULL AND (l_rec.age_of_driver < 5 OR l_rec.age_of_driver > 110) THEN
              add_reject(l_stg(i).stg_line, l_key, 'CLEANED', 'IMPLAUSIBLE_DRIVER_AGE',
                         'Driver age ' || l_rec.age_of_driver || ' is implausible, stored as NULL.', l_raw);
              l_rec.age_of_driver := NULL; l_rec.age_band_of_driver := NULL;
            END IF;
            IF l_rec.engine_capacity_cc IS NOT NULL AND (l_rec.engine_capacity_cc < 1 OR l_rec.engine_capacity_cc > 20000) THEN
              add_reject(l_stg(i).stg_line, l_key, 'CLEANED', 'ENGINE_CC_OUTLIER',
                         'Engine capacity ' || l_rec.engine_capacity_cc || ' cc outside 1-20000, stored as NULL.', l_raw);
              l_rec.engine_capacity_cc := NULL;
            END IF;
            IF l_rec.sex_of_driver IS NOT NULL AND l_rec.sex_of_driver NOT IN (1,2,3) THEN
              l_rec.sex_of_driver := NULL; g_cleaned := g_cleaned + 1;
            END IF;
          END IF;
        EXCEPTION
          WHEN VALUE_ERROR OR INVALID_NUMBER THEN
            l_reason := 'INVALID_NUMBER'; l_text := 'A numeric field contains text: ' || SQLERRM;
        END;

        IF l_reason IS NOT NULL THEN
          add_reject(l_stg(i).stg_line, NVL(l_key, l_stg(i).collision_index), 'REJECTED', l_reason, l_text, l_raw);
        ELSE
          n := n + 1;
          l_good(n) := l_rec;
          l_line(n) := l_stg(i).stg_line;
          l_seen(l_key) := TRUE;
        END IF;
      END LOOP;

      BEGIN
        FORALL i IN 1 .. n SAVE EXCEPTIONS
          INSERT INTO vehicles (collision_index, vehicle_reference, vehicle_type_code, towing_articulation,
                 vehicle_manoeuvre, junction_location, skidding_overturning, hit_object_in_cway,
                 vehicle_leaving_cway, hit_object_off_cway, first_point_impact, journey_purpose,
                 sex_of_driver, age_of_driver, age_band_of_driver, engine_capacity_cc, propulsion_code,
                 generic_make_model, driver_imd_decile, escooter_flag)
          VALUES (l_good(i).collision_index, l_good(i).vehicle_reference, l_good(i).vehicle_type_code,
                 l_good(i).towing_articulation, l_good(i).vehicle_manoeuvre, l_good(i).junction_location,
                 l_good(i).skidding_overturning, l_good(i).hit_object_in_cway, l_good(i).vehicle_leaving_cway,
                 l_good(i).hit_object_off_cway, l_good(i).first_point_impact, l_good(i).journey_purpose,
                 l_good(i).sex_of_driver, l_good(i).age_of_driver, l_good(i).age_band_of_driver,
                 l_good(i).engine_capacity_cc, l_good(i).propulsion_code, l_good(i).generic_make_model,
                 l_good(i).driver_imd_decile, l_good(i).escooter_flag);
        l_loaded := l_loaded + n;
      EXCEPTION
        WHEN e_bulk THEN
          l_loaded := l_loaded + n - SQL%BULK_EXCEPTIONS.COUNT;
          FOR j IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
            add_reject(l_line(SQL%BULK_EXCEPTIONS(j).ERROR_INDEX),
                       l_good(SQL%BULK_EXCEPTIONS(j).ERROR_INDEX).collision_index || '/' ||
                       l_good(SQL%BULK_EXCEPTIONS(j).ERROR_INDEX).vehicle_reference,
                       'REJECTED', 'DB_CONSTRAINT', SQLERRM(-SQL%BULK_EXCEPTIONS(j).ERROR_CODE), NULL);
          END LOOP;
      END;
      flush_rejects(l_run_id, 'VEHICLES');
      COMMIT;
    END LOOP;
    CLOSE c_stg;
    pkg_security.g_bulk_load := FALSE;
    finish_run(l_run_id, l_read, l_loaded);
    RETURN l_run_id;
  EXCEPTION
    WHEN OTHERS THEN
      pkg_security.g_bulk_load := FALSE;
      IF c_stg%ISOPEN THEN CLOSE c_stg; END IF;
      IF l_run_id IS NOT NULL THEN ROLLBACK; fail_run(l_run_id, SQLERRM); END IF;
      RAISE;
  END load_vehicles;

  -- ------------------------------------------------------------------
  -- CASUALTIES
  -- ------------------------------------------------------------------
  FUNCTION load_casualties RETURN NUMBER IS
    CURSOR c_stg IS SELECT * FROM stg_casualties ORDER BY stg_line;
    TYPE t_stg  IS TABLE OF stg_casualties%ROWTYPE;
    TYPE t_good IS TABLE OF casualties%ROWTYPE INDEX BY PLS_INTEGER;
    TYPE t_line IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    l_stg     t_stg;
    l_good    t_good;
    l_line    t_line;
    l_rec     casualties%ROWTYPE;
    l_empty   casualties%ROWTYPE;
    l_parent  t_flag_set;     -- collisions
    l_vehicle t_flag_set;     -- collision/vehicle_ref
    l_seen    t_flag_set;     -- collision/casualty_ref
    s_sev     t_flag_set;
    l_key     VARCHAR2(40);
    l_run_id  NUMBER;
    l_read    NUMBER := 0;
    l_loaded  NUMBER := 0;
    n         PLS_INTEGER;
    l_raw     VARCHAR2(4000);
    l_reason  VARCHAR2(40);
    l_text    VARCHAR2(400);
    e_bulk    EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_bulk, -24381);
  BEGIN
    pkg_security.require_role('DATA_OFFICER');
    l_run_id := start_run('CASUALTIES');
    g_cleaned := 0; g_rejects.DELETE;
    load_set('SELECT collision_index FROM collisions', l_parent);
    load_set('SELECT collision_index || ''/'' || vehicle_reference FROM vehicles', l_vehicle);
    load_set('SELECT collision_index || ''/'' || casualty_reference FROM casualties', l_seen);
    load_set('SELECT TO_CHAR(severity_code) FROM severity_levels', s_sev);

    pkg_security.g_bulk_load := TRUE;
    OPEN c_stg;
    LOOP
      FETCH c_stg BULK COLLECT INTO l_stg LIMIT c_batch_size;
      EXIT WHEN l_stg.COUNT = 0;
      l_good.DELETE; l_line.DELETE; n := 0;

      FOR i IN 1 .. l_stg.COUNT LOOP
        l_read := l_read + 1;
        l_reason := NULL; l_text := NULL;
        l_rec := l_empty;
        l_raw := l_stg(i).collision_index || ',' || l_stg(i).vehicle_reference || ',' || l_stg(i).casualty_reference || ',' ||
                 l_stg(i).casualty_class || ',' || l_stg(i).sex_of_casualty || ',' || l_stg(i).age_of_casualty || ',' ||
                 l_stg(i).casualty_severity || ',' || l_stg(i).casualty_type;
        BEGIN
          l_rec.collision_index    := TRIM(l_stg(i).collision_index);
          l_rec.vehicle_reference  := to_num(l_stg(i).vehicle_reference);
          l_rec.casualty_reference := to_num(l_stg(i).casualty_reference);
          l_key := l_rec.collision_index || '/' || l_rec.casualty_reference;

          IF l_rec.collision_index IS NULL OR l_rec.casualty_reference IS NULL OR l_rec.vehicle_reference IS NULL THEN
            l_reason := 'MISSING_KEY'; l_text := 'collision_index, vehicle_reference or casualty_reference is empty.';
          ELSIF NOT l_parent.EXISTS(l_rec.collision_index) THEN
            l_reason := 'ORPHAN_CASUALTY'; l_text := 'Collision ' || l_rec.collision_index || ' does not exist / was rejected (Rule 3).';
          ELSIF NOT l_vehicle.EXISTS(l_rec.collision_index || '/' || l_rec.vehicle_reference) THEN
            l_reason := 'UNKNOWN_VEHICLE'; l_text := 'Vehicle ' || l_rec.vehicle_reference || ' not found in collision ' || l_rec.collision_index || '.';
          ELSIF l_seen.EXISTS(l_key) THEN
            l_reason := 'DUPLICATE_CASUALTY_REF'; l_text := 'Casualty reference already used in this collision.';
          END IF;

          IF l_reason IS NULL THEN
            l_rec.severity_code  := to_code(l_stg(i).casualty_severity);
            l_rec.casualty_class := to_code(l_stg(i).casualty_class);
            IF l_rec.severity_code IS NULL OR NOT code_ok(l_rec.severity_code, s_sev) THEN
              l_reason := 'INVALID_SEVERITY'; l_text := 'Casualty severity "' || l_stg(i).casualty_severity || '" is not 1/2/3.';
            ELSIF l_rec.casualty_class IS NULL OR l_rec.casualty_class NOT IN (1,2,3) THEN
              l_reason := 'INVALID_CASUALTY_CLASS'; l_text := 'Casualty class must be 1 driver/rider, 2 passenger, 3 pedestrian.';
            END IF;
          END IF;

          IF l_reason IS NULL THEN
            l_rec.sex_of_casualty      := to_code(l_stg(i).sex_of_casualty);
            l_rec.age_of_casualty      := to_code(l_stg(i).age_of_casualty);
            l_rec.age_band_of_casualty := to_code(l_stg(i).age_band_of_casualty);
            l_rec.casualty_type        := to_code(l_stg(i).casualty_type);
            l_rec.pedestrian_location  := to_code(l_stg(i).pedestrian_location);
            l_rec.pedestrian_movement  := to_code(l_stg(i).pedestrian_movement);
            l_rec.car_passenger        := to_code(l_stg(i).car_passenger);
            l_rec.bus_passenger        := to_code(l_stg(i).bus_or_coach_passenger);
            l_rec.casualty_imd_decile  := to_code(l_stg(i).casualty_imd_decile);
            IF l_rec.age_of_casualty IS NOT NULL AND l_rec.age_of_casualty > 110 THEN
              add_reject(l_stg(i).stg_line, l_key, 'CLEANED', 'IMPLAUSIBLE_CASUALTY_AGE',
                         'Casualty age ' || l_rec.age_of_casualty || ' > 110, stored as NULL.', l_raw);
              l_rec.age_of_casualty := NULL; l_rec.age_band_of_casualty := NULL;
            END IF;
            IF l_rec.sex_of_casualty IS NOT NULL AND l_rec.sex_of_casualty NOT IN (1,2,9) THEN
              l_rec.sex_of_casualty := NULL; g_cleaned := g_cleaned + 1;
            END IF;
          END IF;
        EXCEPTION
          WHEN VALUE_ERROR OR INVALID_NUMBER THEN
            l_reason := 'INVALID_NUMBER'; l_text := 'A numeric field contains text: ' || SQLERRM;
        END;

        IF l_reason IS NOT NULL THEN
          add_reject(l_stg(i).stg_line, NVL(l_key, l_stg(i).collision_index), 'REJECTED', l_reason, l_text, l_raw);
        ELSE
          n := n + 1;
          l_good(n) := l_rec;
          l_line(n) := l_stg(i).stg_line;
          l_seen(l_key) := TRUE;
        END IF;
      END LOOP;

      BEGIN
        FORALL i IN 1 .. n SAVE EXCEPTIONS
          INSERT INTO casualties (collision_index, vehicle_reference, casualty_reference, casualty_class,
                 sex_of_casualty, age_of_casualty, age_band_of_casualty, severity_code, casualty_type,
                 pedestrian_location, pedestrian_movement, car_passenger, bus_passenger, casualty_imd_decile)
          VALUES (l_good(i).collision_index, l_good(i).vehicle_reference, l_good(i).casualty_reference,
                 l_good(i).casualty_class, l_good(i).sex_of_casualty, l_good(i).age_of_casualty,
                 l_good(i).age_band_of_casualty, l_good(i).severity_code, l_good(i).casualty_type,
                 l_good(i).pedestrian_location, l_good(i).pedestrian_movement, l_good(i).car_passenger,
                 l_good(i).bus_passenger, l_good(i).casualty_imd_decile);
        l_loaded := l_loaded + n;
      EXCEPTION
        WHEN e_bulk THEN
          l_loaded := l_loaded + n - SQL%BULK_EXCEPTIONS.COUNT;
          FOR j IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
            add_reject(l_line(SQL%BULK_EXCEPTIONS(j).ERROR_INDEX),
                       l_good(SQL%BULK_EXCEPTIONS(j).ERROR_INDEX).collision_index || '/' ||
                       l_good(SQL%BULK_EXCEPTIONS(j).ERROR_INDEX).casualty_reference,
                       'REJECTED', 'DB_CONSTRAINT', SQLERRM(-SQL%BULK_EXCEPTIONS(j).ERROR_CODE), NULL);
          END LOOP;
      END;
      flush_rejects(l_run_id, 'CASUALTIES');
      COMMIT;
    END LOOP;
    CLOSE c_stg;
    pkg_security.g_bulk_load := FALSE;
    finish_run(l_run_id, l_read, l_loaded);
    RETURN l_run_id;
  EXCEPTION
    WHEN OTHERS THEN
      pkg_security.g_bulk_load := FALSE;
      IF c_stg%ISOPEN THEN CLOSE c_stg; END IF;
      IF l_run_id IS NOT NULL THEN ROLLBACK; fail_run(l_run_id, SQLERRM); END IF;
      RAISE;
  END load_casualties;

  -- ------------------------------------------------------------------
  PROCEDURE print_run_summary (p_run_id IN NUMBER) IS
    CURSOR c_reasons IS
      SELECT action_taken, reason_code, COUNT(*) cnt
        FROM etl_rejects WHERE run_id = p_run_id
       GROUP BY action_taken, reason_code ORDER BY action_taken, cnt DESC;
    r etl_runs%ROWTYPE;
  BEGIN
    SELECT * INTO r FROM etl_runs WHERE run_id = p_run_id;
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 60, '-'));
    DBMS_OUTPUT.PUT_LINE('Run ' || r.run_id || '  ' || RPAD(r.source_table, 12) || ' status ' || r.status);
    DBMS_OUTPUT.PUT_LINE('  read     : ' || TO_CHAR(r.rows_read,    '999,999,990'));
    DBMS_OUTPUT.PUT_LINE('  loaded   : ' || TO_CHAR(r.rows_loaded,  '999,999,990'));
    DBMS_OUTPUT.PUT_LINE('  rejected : ' || TO_CHAR(r.rows_rejected,'999,999,990'));
    DBMS_OUTPUT.PUT_LINE('  missing codes set to NULL : ' || TO_CHAR(r.rows_cleaned, '999,999,990'));
    FOR x IN c_reasons LOOP
      DBMS_OUTPUT.PUT_LINE('    ' || RPAD(x.action_taken, 9) || RPAD(x.reason_code, 28) || TO_CHAR(x.cnt, '999,990'));
    END LOOP;
  END print_run_summary;

  PROCEDURE run_full_load (p_stage IN BOOLEAN DEFAULT TRUE) IS
    l_run NUMBER;
  BEGIN
    pkg_security.require_role('DATA_OFFICER');
    IF p_stage THEN stage_all; END IF;
    l_run := load_collisions; print_run_summary(l_run);
    l_run := load_vehicles;   print_run_summary(l_run);
    l_run := load_casualties; print_run_summary(l_run);
  END run_full_load;
END pkg_etl;
/
