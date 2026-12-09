-- =====================================================================
-- 07_pkg_data_ops.sql  (run as RSAMS)
-- DATA OFFICER actions: check, correct, add and delete records.
-- Every procedure: (1) checks the role server-side, (2) validates the
-- business rules, (3) raises a custom exception with a clear message.
-- The triggers then stamp, recount, alert and audit automatically.
-- =====================================================================

CREATE OR REPLACE PACKAGE pkg_data_ops AS
  -- validation functions (also used by the website before submitting)
  FUNCTION collision_exists (p_collision_index IN VARCHAR2) RETURN BOOLEAN;
  FUNCTION is_valid_code    (p_lookup IN VARCHAR2, p_code IN NUMBER) RETURN BOOLEAN;

  PROCEDURE add_collision (
    p_collision_index  IN VARCHAR2,
    p_collision_date   IN DATE,
    p_collision_time   IN VARCHAR2,
    p_police_force     IN NUMBER,
    p_la_code          IN VARCHAR2,
    p_latitude         IN NUMBER,
    p_longitude        IN NUMBER,
    p_severity         IN NUMBER,
    p_road_type        IN NUMBER,
    p_speed_limit      IN NUMBER,
    p_light            IN NUMBER,
    p_weather          IN NUMBER,
    p_surface          IN NUMBER,
    p_urban_rural      IN NUMBER DEFAULT 1);

  -- "fix wrong information": NULL parameter = leave unchanged
  PROCEDURE update_collision (
    p_collision_index  IN VARCHAR2,
    p_severity         IN NUMBER   DEFAULT NULL,
    p_speed_limit      IN NUMBER   DEFAULT NULL,
    p_weather          IN NUMBER   DEFAULT NULL,
    p_surface          IN NUMBER   DEFAULT NULL,
    p_light            IN NUMBER   DEFAULT NULL,
    p_road_type        IN NUMBER   DEFAULT NULL,
    p_collision_date   IN DATE     DEFAULT NULL,
    p_collision_time   IN VARCHAR2 DEFAULT NULL,
    p_latitude         IN NUMBER   DEFAULT NULL,
    p_longitude        IN NUMBER   DEFAULT NULL,
    p_reason           IN VARCHAR2 DEFAULT NULL);

  PROCEDURE verify_collision (p_collision_index IN VARCHAR2);
  PROCEDURE delete_collision (p_collision_index IN VARCHAR2, p_reason IN VARCHAR2);

  PROCEDURE add_vehicle (
    p_collision_index  IN VARCHAR2,
    p_vehicle_ref      IN NUMBER,
    p_vehicle_type     IN NUMBER,
    p_driver_sex       IN NUMBER DEFAULT NULL,
    p_driver_age       IN NUMBER DEFAULT NULL,
    p_engine_cc        IN NUMBER DEFAULT NULL,
    p_manoeuvre        IN NUMBER DEFAULT NULL);
  PROCEDURE delete_vehicle (p_collision_index IN VARCHAR2, p_vehicle_ref IN NUMBER);

  PROCEDURE add_casualty (
    p_collision_index  IN VARCHAR2,
    p_casualty_ref     IN NUMBER,
    p_vehicle_ref      IN NUMBER,
    p_casualty_class   IN NUMBER,
    p_severity         IN NUMBER,
    p_sex              IN NUMBER DEFAULT NULL,
    p_age              IN NUMBER DEFAULT NULL);
  PROCEDURE update_casualty_severity (p_collision_index IN VARCHAR2, p_casualty_ref IN NUMBER,
                                      p_severity IN NUMBER, p_reason IN VARCHAR2 DEFAULT NULL);
  PROCEDURE delete_casualty (p_collision_index IN VARCHAR2, p_casualty_ref IN NUMBER);

  -- Lists the most recent unverified collisions (explicit cursor + DBMS_OUTPUT)
  PROCEDURE print_unverified (p_limit IN PLS_INTEGER DEFAULT 10);
  FUNCTION  get_collision (p_collision_index IN VARCHAR2) RETURN SYS_REFCURSOR;
  FUNCTION  get_rejects (p_limit IN PLS_INTEGER DEFAULT 200) RETURN SYS_REFCURSOR;
  PROCEDURE run_etl;
END pkg_data_ops;
/

CREATE OR REPLACE PACKAGE BODY pkg_data_ops AS
  c_role CONSTANT VARCHAR2(30) := 'DATA_OFFICER';

  FUNCTION collision_exists (p_collision_index IN VARCHAR2) RETURN BOOLEAN IS
    l_n PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO l_n FROM collisions WHERE collision_index = UPPER(TRIM(p_collision_index));
    RETURN l_n > 0;
  END collision_exists;

  FUNCTION is_valid_code (p_lookup IN VARCHAR2, p_code IN NUMBER) RETURN BOOLEAN IS
    l_n PLS_INTEGER;
  BEGIN
    IF p_code IS NULL THEN RETURN TRUE; END IF;
    CASE UPPER(p_lookup)
      WHEN 'SEVERITY'     THEN SELECT COUNT(*) INTO l_n FROM severity_levels    WHERE severity_code     = p_code;
      WHEN 'POLICE_FORCE' THEN SELECT COUNT(*) INTO l_n FROM police_forces      WHERE police_force_code = p_code;
      WHEN 'ROAD_TYPE'    THEN SELECT COUNT(*) INTO l_n FROM road_types         WHERE road_type_code    = p_code;
      WHEN 'LIGHT'        THEN SELECT COUNT(*) INTO l_n FROM light_conditions   WHERE light_code        = p_code;
      WHEN 'WEATHER'      THEN SELECT COUNT(*) INTO l_n FROM weather_conditions WHERE weather_code      = p_code;
      WHEN 'SURFACE'      THEN SELECT COUNT(*) INTO l_n FROM road_surfaces      WHERE surface_code      = p_code;
      WHEN 'VEHICLE_TYPE' THEN SELECT COUNT(*) INTO l_n FROM vehicle_types      WHERE vehicle_type_code = p_code;
      ELSE l_n := 0;
    END CASE;
    RETURN l_n > 0;
  END is_valid_code;

  -- ------------------------------------------------------------------
  PROCEDURE check_code (p_lookup VARCHAR2, p_code NUMBER) IS
  BEGIN
    IF NOT is_valid_code(p_lookup, p_code) THEN
      pkg_err.raise_error(pkg_err.c_invalid_value, LOWER(p_lookup) || ' code ' || p_code || ' does not exist in the lookup table.');
    END IF;
  END check_code;

  PROCEDURE check_location (p_lat NUMBER, p_lon NUMBER) IS
  BEGIN
    IF p_lat IS NULL OR p_lon IS NULL THEN
      pkg_err.raise_error(pkg_err.c_invalid_value, 'Latitude and longitude are required.');
    ELSIF p_lat NOT BETWEEN 49 AND 61 OR p_lon NOT BETWEEN -9 AND 3 THEN
      pkg_err.raise_error(pkg_err.c_invalid_value,
        'Location ' || p_lat || ', ' || p_lon || ' is outside Great Britain (lat 49..61, lon -9..3).');
    END IF;
  END check_location;

  PROCEDURE check_time (p_time VARCHAR2) IS
  BEGIN
    IF p_time IS NOT NULL AND NOT REGEXP_LIKE(p_time, '^([01][0-9]|2[0-3]):[0-5][0-9]$') THEN
      pkg_err.raise_error(pkg_err.c_invalid_value, 'Time "' || p_time || '" must be HH24:MI, e.g. 17:45.');
    END IF;
  END check_time;

  PROCEDURE check_date (p_date DATE) IS
  BEGIN
    IF p_date IS NULL THEN
      pkg_err.raise_error(pkg_err.c_invalid_value, 'Collision date is required.');
    ELSIF p_date > SYSDATE THEN
      pkg_err.raise_error(pkg_err.c_invalid_value, 'Collision date ' || TO_CHAR(p_date, 'DD-MON-YYYY') || ' is in the future.');
    END IF;
  END check_date;

  PROCEDURE check_speed (p_speed NUMBER) IS
  BEGIN
    IF p_speed IS NOT NULL AND p_speed NOT IN (20,30,40,50,60,70) THEN
      pkg_err.raise_error(pkg_err.c_invalid_value, 'Speed limit ' || p_speed || ' mph is not a UK limit (20/30/40/50/60/70).');
    END IF;
  END check_speed;

  PROCEDURE require_collision (p_collision_index VARCHAR2) IS
  BEGIN
    IF NOT collision_exists(p_collision_index) THEN
      pkg_err.raise_error(pkg_err.c_missing_parent,
        'Collision ' || p_collision_index || ' does not exist. Add the collision first (Rules 2 and 3).');
    END IF;
  END require_collision;

  -- ------------------------------------------------------------------
  PROCEDURE add_collision (
    p_collision_index IN VARCHAR2, p_collision_date IN DATE, p_collision_time IN VARCHAR2,
    p_police_force IN NUMBER, p_la_code IN VARCHAR2, p_latitude IN NUMBER, p_longitude IN NUMBER,
    p_severity IN NUMBER, p_road_type IN NUMBER, p_speed_limit IN NUMBER, p_light IN NUMBER,
    p_weather IN NUMBER, p_surface IN NUMBER, p_urban_rural IN NUMBER DEFAULT 1) IS
    l_index collisions.collision_index%TYPE := UPPER(TRIM(p_collision_index));
    l_n     PLS_INTEGER;
  BEGIN
    pkg_security.require_role(c_role);
    IF l_index IS NULL OR NOT REGEXP_LIKE(l_index, '^[0-9]{4}[0-9A-Z]{5,9}$') THEN
      pkg_err.raise_error(pkg_err.c_invalid_value,
        'Collision ID "' || p_collision_index || '" must be the year followed by the police reference, e.g. 2025ABC123456.');
    END IF;
    IF collision_exists(l_index) THEN                                             -- Rule 1
      pkg_err.raise_error(pkg_err.c_duplicate_key, 'Collision ID ' || l_index || ' already exists. Collision IDs must be unique.');
    END IF;
    check_date(p_collision_date);
    IF SUBSTR(l_index, 1, 4) <> TO_CHAR(p_collision_date, 'YYYY') THEN
      pkg_err.raise_error(pkg_err.c_invalid_value, 'Collision ID must start with the collision year ' || TO_CHAR(p_collision_date, 'YYYY') || '.');
    END IF;
    check_time(p_collision_time);
    check_location(p_latitude, p_longitude);
    check_speed(p_speed_limit);
    IF p_severity IS NULL THEN pkg_err.raise_error(pkg_err.c_invalid_value, 'Severity is required.'); END IF;
    check_code('SEVERITY', p_severity);
    IF p_police_force IS NULL THEN pkg_err.raise_error(pkg_err.c_invalid_value, 'Police force is required.'); END IF;
    check_code('POLICE_FORCE', p_police_force);
    check_code('ROAD_TYPE', p_road_type);
    check_code('LIGHT', p_light);
    check_code('WEATHER', p_weather);
    check_code('SURFACE', p_surface);
    IF p_la_code IS NOT NULL THEN
      SELECT COUNT(*) INTO l_n FROM local_authorities WHERE la_code = UPPER(p_la_code);
      IF l_n = 0 THEN pkg_err.raise_error(pkg_err.c_invalid_value, 'Local authority ' || p_la_code || ' does not exist.'); END IF;
    END IF;

    INSERT INTO collisions (collision_index, collision_ref_no, collision_year, collision_date, collision_time,
                            police_force_code, la_code, latitude, longitude, severity_code, road_type_code,
                            speed_limit, light_code, weather_code, surface_code, urban_rural)
    VALUES (l_index, SUBSTR(l_index, 5), TO_NUMBER(SUBSTR(l_index, 1, 4)), TRUNC(p_collision_date), p_collision_time,
            p_police_force, UPPER(p_la_code), p_latitude, p_longitude, p_severity, p_road_type,
            p_speed_limit, p_light, p_weather, p_surface, p_urban_rural);
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('OK: collision ' || l_index || ' added. Add its vehicles and casualties next.');
  END add_collision;

  PROCEDURE update_collision (
    p_collision_index IN VARCHAR2, p_severity IN NUMBER DEFAULT NULL, p_speed_limit IN NUMBER DEFAULT NULL,
    p_weather IN NUMBER DEFAULT NULL, p_surface IN NUMBER DEFAULT NULL, p_light IN NUMBER DEFAULT NULL,
    p_road_type IN NUMBER DEFAULT NULL, p_collision_date IN DATE DEFAULT NULL, p_collision_time IN VARCHAR2 DEFAULT NULL,
    p_latitude IN NUMBER DEFAULT NULL, p_longitude IN NUMBER DEFAULT NULL, p_reason IN VARCHAR2 DEFAULT NULL) IS
    l_old collisions%ROWTYPE;
  BEGIN
    pkg_security.require_role(c_role);
    BEGIN
      SELECT * INTO l_old FROM collisions WHERE collision_index = UPPER(TRIM(p_collision_index)) FOR UPDATE;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      pkg_err.raise_error(pkg_err.c_not_found, 'Collision ' || p_collision_index || ' not found.');
    END;
    IF p_reason IS NULL THEN
      pkg_err.raise_error(pkg_err.c_invalid_value, 'A reason is required when correcting a record.');
    END IF;
    IF p_collision_date IS NOT NULL THEN
      check_date(p_collision_date);
      IF EXTRACT(YEAR FROM p_collision_date) <> l_old.collision_year THEN
        pkg_err.raise_error(pkg_err.c_invalid_value, 'The corrected date must stay in ' || l_old.collision_year || ' (it is part of the collision ID).');
      END IF;
    END IF;
    check_time(p_collision_time);
    check_speed(p_speed_limit);
    check_code('SEVERITY', p_severity);
    check_code('WEATHER', p_weather);
    check_code('SURFACE', p_surface);
    check_code('LIGHT', p_light);
    check_code('ROAD_TYPE', p_road_type);
    check_location(NVL(p_latitude, l_old.latitude), NVL(p_longitude, l_old.longitude));

    UPDATE collisions
       SET severity_code  = NVL(p_severity, severity_code),
           speed_limit    = NVL(p_speed_limit, speed_limit),
           weather_code   = NVL(p_weather, weather_code),
           surface_code   = NVL(p_surface, surface_code),
           light_code     = NVL(p_light, light_code),
           road_type_code = NVL(p_road_type, road_type_code),
           collision_date = NVL(TRUNC(p_collision_date), collision_date),
           collision_time = NVL(p_collision_time, collision_time),
           latitude       = NVL(p_latitude, latitude),
           longitude      = NVL(p_longitude, longitude)
     WHERE collision_index = l_old.collision_index;
    pkg_security.audit_event('CORRECTION_REASON', 'COLLISIONS', l_old.collision_index, NULL, NULL, p_reason);
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('OK: collision ' || l_old.collision_index || ' corrected.');
  END update_collision;

  PROCEDURE verify_collision (p_collision_index IN VARCHAR2) IS
  BEGIN
    pkg_security.require_role(c_role);
    UPDATE collisions
       SET is_verified = 'Y', verified_by = pkg_security.current_username, verified_at = SYSTIMESTAMP
     WHERE collision_index = UPPER(TRIM(p_collision_index));
    IF SQL%ROWCOUNT = 0 THEN
      pkg_err.raise_error(pkg_err.c_not_found, 'Collision ' || p_collision_index || ' not found.');
    END IF;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('OK: collision ' || UPPER(p_collision_index) || ' marked as verified.');
  END verify_collision;

  PROCEDURE delete_collision (p_collision_index IN VARCHAR2, p_reason IN VARCHAR2) IS
    l_index collisions.collision_index%TYPE := UPPER(TRIM(p_collision_index));
    l_cas   PLS_INTEGER;
    l_veh   PLS_INTEGER;
  BEGIN
    pkg_security.require_role(c_role);
    IF NOT collision_exists(l_index) THEN
      pkg_err.raise_error(pkg_err.c_not_found, 'Collision ' || p_collision_index || ' not found.');
    END IF;
    IF p_reason IS NULL OR LENGTH(TRIM(p_reason)) < 5 THEN
      pkg_err.raise_error(pkg_err.c_invalid_value, 'Deleting a collision needs a reason (at least 5 characters).');
    END IF;
    -- children first; every row is audited by the row triggers
    DELETE FROM casualties WHERE collision_index = l_index; l_cas := SQL%ROWCOUNT;
    DELETE FROM vehicles   WHERE collision_index = l_index; l_veh := SQL%ROWCOUNT;
    DELETE FROM collisions WHERE collision_index = l_index;
    pkg_security.audit_event('DELETE_REASON', 'COLLISIONS', l_index, NULL, NULL,
      p_reason || ' (removed ' || l_veh || ' vehicles, ' || l_cas || ' casualties)');
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('OK: collision ' || l_index || ' deleted with ' || l_veh || ' vehicles and ' || l_cas || ' casualties.');
  END delete_collision;

  -- ------------------------------------------------------------------
  PROCEDURE add_vehicle (
    p_collision_index IN VARCHAR2, p_vehicle_ref IN NUMBER, p_vehicle_type IN NUMBER,
    p_driver_sex IN NUMBER DEFAULT NULL, p_driver_age IN NUMBER DEFAULT NULL,
    p_engine_cc IN NUMBER DEFAULT NULL, p_manoeuvre IN NUMBER DEFAULT NULL) IS
    l_index collisions.collision_index%TYPE := UPPER(TRIM(p_collision_index));
    l_n     PLS_INTEGER;
  BEGIN
    pkg_security.require_role(c_role);
    require_collision(l_index);                                                   -- Rule 2
    IF p_vehicle_ref IS NULL OR p_vehicle_ref < 1 THEN
      pkg_err.raise_error(pkg_err.c_invalid_value, 'Vehicle reference must be 1 or more.');
    END IF;
    SELECT COUNT(*) INTO l_n FROM vehicles WHERE collision_index = l_index AND vehicle_reference = p_vehicle_ref;
    IF l_n > 0 THEN                                                               -- Rule 4
      pkg_err.raise_error(pkg_err.c_duplicate_key,
        'Vehicle reference ' || p_vehicle_ref || ' already exists in collision ' || l_index || '.');
    END IF;
    IF p_vehicle_type IS NULL THEN pkg_err.raise_error(pkg_err.c_invalid_value, 'Vehicle type is required.'); END IF;
    check_code('VEHICLE_TYPE', p_vehicle_type);
    IF p_driver_age IS NOT NULL AND p_driver_age NOT BETWEEN 5 AND 110 THEN
      pkg_err.raise_error(pkg_err.c_invalid_value, 'Driver age ' || p_driver_age || ' must be between 5 and 110.');
    END IF;
    IF p_driver_sex IS NOT NULL AND p_driver_sex NOT IN (1,2,3) THEN
      pkg_err.raise_error(pkg_err.c_invalid_value, 'Driver sex must be 1 male, 2 female or 3 not known.');
    END IF;
    IF p_engine_cc IS NOT NULL AND p_engine_cc NOT BETWEEN 1 AND 20000 THEN
      pkg_err.raise_error(pkg_err.c_invalid_value, 'Engine capacity must be between 1 and 20000 cc.');
    END IF;
    INSERT INTO vehicles (collision_index, vehicle_reference, vehicle_type_code, sex_of_driver,
                          age_of_driver, engine_capacity_cc, vehicle_manoeuvre)
    VALUES (l_index, p_vehicle_ref, p_vehicle_type, p_driver_sex, p_driver_age, p_engine_cc, p_manoeuvre);
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('OK: vehicle ' || p_vehicle_ref || ' added to collision ' || l_index || '.');
  END add_vehicle;

  PROCEDURE delete_vehicle (p_collision_index IN VARCHAR2, p_vehicle_ref IN NUMBER) IS
    l_index collisions.collision_index%TYPE := UPPER(TRIM(p_collision_index));
    l_n     PLS_INTEGER;
  BEGIN
    pkg_security.require_role(c_role);
    SELECT COUNT(*) INTO l_n FROM casualties WHERE collision_index = l_index AND vehicle_reference = p_vehicle_ref;
    IF l_n > 0 THEN
      pkg_err.raise_error(pkg_err.c_has_children,
        'Vehicle ' || p_vehicle_ref || ' has ' || l_n || ' casualty record(s). Delete or move them first.');
    END IF;
    DELETE FROM vehicles WHERE collision_index = l_index AND vehicle_reference = p_vehicle_ref;
    IF SQL%ROWCOUNT = 0 THEN
      pkg_err.raise_error(pkg_err.c_not_found, 'Vehicle ' || p_vehicle_ref || ' not found in collision ' || l_index || '.');
    END IF;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('OK: vehicle ' || p_vehicle_ref || ' deleted from ' || l_index || '.');
  END delete_vehicle;

  -- ------------------------------------------------------------------
  PROCEDURE add_casualty (
    p_collision_index IN VARCHAR2, p_casualty_ref IN NUMBER, p_vehicle_ref IN NUMBER,
    p_casualty_class IN NUMBER, p_severity IN NUMBER, p_sex IN NUMBER DEFAULT NULL, p_age IN NUMBER DEFAULT NULL) IS
    l_index collisions.collision_index%TYPE := UPPER(TRIM(p_collision_index));
    l_n     PLS_INTEGER;
  BEGIN
    pkg_security.require_role(c_role);
    require_collision(l_index);                                                   -- Rule 3
    SELECT COUNT(*) INTO l_n FROM vehicles WHERE collision_index = l_index AND vehicle_reference = p_vehicle_ref;
    IF l_n = 0 THEN
      pkg_err.raise_error(pkg_err.c_missing_parent,
        'Vehicle ' || p_vehicle_ref || ' does not exist in collision ' || l_index || '. Add the vehicle first.');
    END IF;
    IF p_casualty_ref IS NULL OR p_casualty_ref < 1 THEN
      pkg_err.raise_error(pkg_err.c_invalid_value, 'Casualty reference must be 1 or more.');
    END IF;
    SELECT COUNT(*) INTO l_n FROM casualties WHERE collision_index = l_index AND casualty_reference = p_casualty_ref;
    IF l_n > 0 THEN
      pkg_err.raise_error(pkg_err.c_duplicate_key,
        'Casualty reference ' || p_casualty_ref || ' already exists in collision ' || l_index || '.');
    END IF;
    IF p_casualty_class NOT IN (1,2,3) OR p_casualty_class IS NULL THEN
      pkg_err.raise_error(pkg_err.c_invalid_value, 'Casualty class must be 1 driver/rider, 2 passenger or 3 pedestrian.');
    END IF;
    IF p_severity IS NULL THEN pkg_err.raise_error(pkg_err.c_invalid_value, 'Severity is required.'); END IF;
    check_code('SEVERITY', p_severity);
    IF p_age IS NOT NULL AND p_age NOT BETWEEN 0 AND 110 THEN
      pkg_err.raise_error(pkg_err.c_invalid_value, 'Casualty age must be between 0 and 110.');
    END IF;
    IF p_sex IS NOT NULL AND p_sex NOT IN (1,2,9) THEN
      pkg_err.raise_error(pkg_err.c_invalid_value, 'Casualty sex must be 1 male, 2 female or 9 unknown.');
    END IF;
    INSERT INTO casualties (collision_index, vehicle_reference, casualty_reference, casualty_class,
                            severity_code, sex_of_casualty, age_of_casualty)
    VALUES (l_index, p_vehicle_ref, p_casualty_ref, p_casualty_class, p_severity, p_sex, p_age);
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('OK: casualty ' || p_casualty_ref || ' added to collision ' || l_index || '.');
  END add_casualty;

  PROCEDURE update_casualty_severity (p_collision_index IN VARCHAR2, p_casualty_ref IN NUMBER,
                                      p_severity IN NUMBER, p_reason IN VARCHAR2 DEFAULT NULL) IS
    l_index collisions.collision_index%TYPE := UPPER(TRIM(p_collision_index));
  BEGIN
    pkg_security.require_role(c_role);
    IF p_severity IS NULL THEN pkg_err.raise_error(pkg_err.c_invalid_value, 'Severity is required.'); END IF;
    check_code('SEVERITY', p_severity);
    IF p_reason IS NULL THEN
      pkg_err.raise_error(pkg_err.c_invalid_value, 'A reason is required when correcting a record.');
    END IF;
    UPDATE casualties SET severity_code = p_severity
     WHERE collision_index = l_index AND casualty_reference = p_casualty_ref;
    IF SQL%ROWCOUNT = 0 THEN
      pkg_err.raise_error(pkg_err.c_not_found, 'Casualty ' || p_casualty_ref || ' not found in collision ' || l_index || '.');
    END IF;
    -- keep the collision severity = worst casualty severity
    UPDATE collisions c
       SET c.severity_code = (SELECT MIN(severity_code) FROM casualties x WHERE x.collision_index = l_index)
     WHERE c.collision_index = l_index
       AND c.severity_code <> (SELECT MIN(severity_code) FROM casualties x WHERE x.collision_index = l_index);
    pkg_security.audit_event('CORRECTION_REASON', 'CASUALTIES', l_index || '/C' || p_casualty_ref, NULL, NULL, p_reason);
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('OK: casualty ' || p_casualty_ref || ' in ' || l_index || ' now has severity ' || p_severity || '.');
  END update_casualty_severity;

  PROCEDURE delete_casualty (p_collision_index IN VARCHAR2, p_casualty_ref IN NUMBER) IS
  BEGIN
    pkg_security.require_role(c_role);
    DELETE FROM casualties WHERE collision_index = UPPER(TRIM(p_collision_index)) AND casualty_reference = p_casualty_ref;
    IF SQL%ROWCOUNT = 0 THEN
      pkg_err.raise_error(pkg_err.c_not_found, 'Casualty ' || p_casualty_ref || ' not found in collision ' || p_collision_index || '.');
    END IF;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('OK: casualty deleted.');
  END delete_casualty;

  -- ------------------------------------------------------------------
  PROCEDURE print_unverified (p_limit IN PLS_INTEGER DEFAULT 10) IS
    CURSOR c_unverified IS
      SELECT c.collision_index, c.collision_date, c.collision_time, s.severity_name, f.force_name,
             c.number_of_vehicles, c.number_of_casualties
        FROM collisions c
        JOIN severity_levels s ON s.severity_code = c.severity_code
        JOIN police_forces  f ON f.police_force_code = c.police_force_code
       WHERE c.is_verified = 'N'
       ORDER BY c.severity_code, c.collision_date DESC;
    r     c_unverified%ROWTYPE;
    l_cnt PLS_INTEGER := 0;
  BEGIN
    pkg_security.require_role('DATA_OFFICER,ANALYST');
    DBMS_OUTPUT.PUT_LINE(RPAD('Collision', 15) || RPAD('Date', 12) || RPAD('Time', 7) || RPAD('Severity', 10) ||
                         RPAD('Police force', 24) || 'Veh Cas');
    OPEN c_unverified;
    LOOP
      FETCH c_unverified INTO r;
      EXIT WHEN c_unverified%NOTFOUND OR l_cnt >= p_limit;
      l_cnt := l_cnt + 1;
      DBMS_OUTPUT.PUT_LINE(RPAD(r.collision_index, 15) || RPAD(TO_CHAR(r.collision_date, 'DD-MM-YYYY'), 12) ||
                           RPAD(NVL(r.collision_time, '-'), 7) || RPAD(r.severity_name, 10) ||
                           RPAD(r.force_name, 24) || LPAD(r.number_of_vehicles, 3) || LPAD(r.number_of_casualties, 4));
    END LOOP;
    CLOSE c_unverified;
  END print_unverified;

  FUNCTION get_collision (p_collision_index IN VARCHAR2) RETURN SYS_REFCURSOR IS
    l_rc SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role('DATA_OFFICER,ANALYST');
    OPEN l_rc FOR
      SELECT c.collision_index, c.collision_date, c.collision_time, s.severity_name AS severity,
             f.force_name AS police_force, la.la_name AS local_authority, c.latitude, c.longitude,
             rt.road_type_name AS road_type, c.speed_limit, lc.light_name AS light,
             w.weather_name AS weather, rs.surface_name AS road_surface,
             c.number_of_vehicles, c.number_of_casualties, c.is_verified, c.verified_by,
             c.created_by, c.updated_by, c.updated_at
        FROM collisions c
        JOIN severity_levels s ON s.severity_code = c.severity_code
        JOIN police_forces f ON f.police_force_code = c.police_force_code
        LEFT JOIN local_authorities la ON la.la_code = c.la_code
        LEFT JOIN road_types rt ON rt.road_type_code = c.road_type_code
        LEFT JOIN light_conditions lc ON lc.light_code = c.light_code
        LEFT JOIN weather_conditions w ON w.weather_code = c.weather_code
        LEFT JOIN road_surfaces rs ON rs.surface_code = c.surface_code
       WHERE c.collision_index = UPPER(TRIM(p_collision_index));
    RETURN l_rc;
  END get_collision;

  FUNCTION get_rejects (p_limit IN PLS_INTEGER DEFAULT 200) RETURN SYS_REFCURSOR IS
    l_rc SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role('DATA_OFFICER,ADMIN');
    OPEN l_rc FOR
      SELECT r.run_id, r.source_table, r.source_line, r.source_key, r.action_taken, r.reason_code,
             r.reason_text, r.raw_record, r.logged_at
        FROM etl_rejects r
       ORDER BY r.reject_id DESC
       FETCH FIRST p_limit ROWS ONLY;
    RETURN l_rc;
  END get_rejects;

  PROCEDURE run_etl IS
  BEGIN
    pkg_security.require_role(c_role);
    pkg_etl.run_full_load(TRUE);
  END run_etl;
END pkg_data_ops;
/
