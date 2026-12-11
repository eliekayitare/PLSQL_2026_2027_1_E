-- =====================================================================
-- AeroState: 21_api_pkg.sql
-- AEROSTATE_API: Option B of the project. ONE procedure per user action.
-- Every procedure:
--   1) starts with aerostate_security.check_access (role + active account),
--   2) validates its inputs and raises a clear custom error if they are bad,
--   3) does the work, 4) COMMITs and prints the result with DBMS_OUTPUT.
-- The business rules themselves stay in the triggers (R5 close rule, audit,
-- alert raising), so they also protect direct SQL, not only this package.
-- Needs: 05 (security), 07 (loader), 12 (audit), triggers 14-19, 22 (views), 23 (forecast).
-- Run first in SQL Developer:  SET SERVEROUTPUT ON
-- =====================================================================
CREATE OR REPLACE PACKAGE aerostate_api AS
  -- Custom exceptions of this package, tied to their error numbers so callers
  -- can catch them by name.
  e_alert_not_open EXCEPTION;   -- alert does not exist or is already CLOSED
  e_invalid_input  EXCEPTION;   -- bad value, or a route/role/user not found
  PRAGMA EXCEPTION_INIT(e_alert_not_open, -20020);
  PRAGMA EXCEPTION_INIT(e_invalid_input,  -20021);

  -- ADMIN: load staging data into the real tables (calls the loader)
  PROCEDURE load_flights (p_username IN VARCHAR2);

  -- CONTROLLER: set (or change) the alert limits of one route
  PROCEDURE set_threshold (p_username       IN VARCHAR2,
                           p_origin         IN VARCHAR2,
                           p_dest           IN VARCHAR2,
                           p_max_delay_rate IN NUMBER,
                           p_min_flights    IN NUMBER);

  -- CONTROLLER: close an OPEN alert; a written note is required (rule R5)
  PROCEDURE close_alert (p_username IN VARCHAR2,
                         p_alert_id IN NUMBER,
                         p_note     IN VARCHAR2);

  -- ADMIN: create an account
  PROCEDURE create_user (p_username  IN VARCHAR2,
                         p_new_user  IN VARCHAR2,
                         p_full_name IN VARCHAR2,
                         p_role_name IN VARCHAR2);

  -- ADMIN: activate or deactivate an account
  PROCEDURE set_user_status (p_username IN VARCHAR2,
                             p_target   IN VARCHAR2,
                             p_status   IN VARCHAR2);

  -- Any active user: print the worst OPEN alerts
  PROCEDURE show_open_alerts (p_username IN VARCHAR2, p_limit IN NUMBER DEFAULT 10);

  -- ADMIN or CONTROLLER: re-run the forecast back-test (two methods) and forecast
  -- the next p_days days with the better one (see 23_forecast_pkg.sql)
  PROCEDURE run_forecast (p_username IN VARCHAR2, p_days IN NUMBER DEFAULT 7);

  -- Any active user: print the method comparison and the latest forecast
  PROCEDURE show_forecast (p_username IN VARCHAR2);

  -- Function: number of OPEN alerts (used by show_open_alerts, handy in SQL)
  FUNCTION count_open_alerts RETURN NUMBER;
END aerostate_api;
/

CREATE OR REPLACE PACKAGE BODY aerostate_api AS

  PROCEDURE load_flights (p_username IN VARCHAR2) IS
  BEGIN
    -- run_load checks that the user is an active ADMIN, so no check is repeated here
    aerostate_loader.run_load(p_username);
  END load_flights;

  PROCEDURE set_threshold (p_username       IN VARCHAR2,
                           p_origin         IN VARCHAR2,
                           p_dest           IN VARCHAR2,
                           p_max_delay_rate IN NUMBER,
                           p_min_flights    IN NUMBER) IS
    l_route_id routes.route_id%TYPE;
    l_user_id  users.user_id%TYPE;
  BEGIN
    aerostate_security.check_access(p_username, 'CONTROLLER');
    l_user_id := aerostate_security.get_user_id(p_username);

    -- Validate the inputs before touching the table (clear messages instead of
    -- a raw constraint error). Ranges match ck_thr_rate and ck_thr_window.
    IF p_max_delay_rate IS NULL OR p_max_delay_rate NOT BETWEEN 0 AND 100 THEN
      RAISE_APPLICATION_ERROR(-20021, 'Invalid input: max delay rate must be between 0 and 100.');
    END IF;
    IF p_min_flights IS NULL OR p_min_flights NOT BETWEEN 5 AND 1000 THEN
      RAISE_APPLICATION_ERROR(-20021, 'Invalid input: minimum flights per day must be between 5 and 1000.');
    END IF;

    -- Find the route from its two airport codes
    BEGIN
      SELECT route_id INTO l_route_id
      FROM   routes
      WHERE  origin_code = UPPER(p_origin) AND dest_code = UPPER(p_dest);
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20021,
          'Invalid input: no route ' || UPPER(p_origin) || ' -> ' || UPPER(p_dest) || '.');
    END;

    -- One row per route: update it if it exists, insert it otherwise.
    -- The audit trigger records the old and new values by itself.
    MERGE INTO risk_thresholds t
    USING (SELECT l_route_id AS route_id FROM dual) s
    ON    (t.route_id = s.route_id)
    WHEN MATCHED THEN
      UPDATE SET t.max_delay_rate = p_max_delay_rate,
                 t.window_size    = p_min_flights,
                 t.set_by         = l_user_id,
                 t.updated_at     = SYSDATE
    WHEN NOT MATCHED THEN
      INSERT (route_id, max_delay_rate, window_size, set_by)
      VALUES (l_route_id, p_max_delay_rate, p_min_flights, l_user_id);

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Threshold set for ' || UPPER(p_origin) || ' -> ' || UPPER(p_dest)
      || ': alert above ' || p_max_delay_rate || '% delayed, from '
      || p_min_flights || ' flights a day.');
  END set_threshold;

  PROCEDURE close_alert (p_username IN VARCHAR2,
                         p_alert_id IN NUMBER,
                         p_note     IN VARCHAR2) IS
  BEGIN
    aerostate_security.check_access(p_username, 'CONTROLLER');

    -- Rule R5 (controller only, note required) is enforced by trigger
    -- trg_alerts_close_rule, which also fills closed_by and closed_at.
    UPDATE alerts
    SET    status = 'CLOSED', action_note = p_note
    WHERE  alert_id = p_alert_id AND status = 'OPEN';

    -- Nothing updated: the alert does not exist or was closed already
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20020,
        'Alert ' || p_alert_id || ' does not exist or is not OPEN.');
    END IF;

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Alert ' || p_alert_id || ' closed by ' || p_username || '.');
  END close_alert;

  PROCEDURE create_user (p_username  IN VARCHAR2,
                         p_new_user  IN VARCHAR2,
                         p_full_name IN VARCHAR2,
                         p_role_name IN VARCHAR2) IS
    l_role_id roles.role_id%TYPE;
  BEGIN
    aerostate_security.check_access(p_username, 'ADMIN');

    BEGIN
      SELECT role_id INTO l_role_id FROM roles WHERE role_name = UPPER(p_role_name);
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20021,
          'Invalid input: unknown role "' || p_role_name || '" (use ADMIN, CONTROLLER or AGENT).');
    END;

    BEGIN
      INSERT INTO users (username, full_name, role_id)
      VALUES (p_new_user, p_full_name, l_role_id);
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN      -- uq_users_name: username already used
        RAISE_APPLICATION_ERROR(-20021,
          'Invalid input: username "' || p_new_user || '" already exists.');
    END;

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('User ' || p_new_user || ' created with role ' || UPPER(p_role_name) || '.');
  END create_user;

  PROCEDURE set_user_status (p_username IN VARCHAR2,
                             p_target   IN VARCHAR2,
                             p_status   IN VARCHAR2) IS
  BEGIN
    aerostate_security.check_access(p_username, 'ADMIN');

    IF UPPER(p_status) NOT IN ('ACTIVE', 'INACTIVE') THEN
      RAISE_APPLICATION_ERROR(-20021, 'Invalid input: status must be ACTIVE or INACTIVE.');
    END IF;

    UPDATE users SET status = UPPER(p_status) WHERE username = p_target;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20021, 'Invalid input: unknown user "' || p_target || '".');
    END IF;

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('User ' || p_target || ' is now ' || UPPER(p_status) || '.');
  END set_user_status;

  PROCEDURE run_forecast (p_username IN VARCHAR2, p_days IN NUMBER DEFAULT 7) IS
  BEGIN
    -- Each forecast procedure checks the role itself (ADMIN or CONTROLLER)
    aerostate_forecast.run_backtest(p_username);          -- compare the two methods
    aerostate_forecast.forecast_next(p_username, p_days); -- forecast with the better one
  END run_forecast;

  PROCEDURE show_forecast (p_username IN VARCHAR2) IS
    l_found BOOLEAN := FALSE;
  BEGIN
    aerostate_security.check_access(p_username, 'ADMIN,CONTROLLER,AGENT');

    DBMS_OUTPUT.PUT_LINE('Method comparison (average error in points of delay rate):');
    FOR m IN (SELECT method, days_tested, mae FROM v_forecast_accuracy ORDER BY rank_no) LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || RPAD(m.method, 12) || ' MAE ' || m.mae
                           || ' over ' || m.days_tested || ' days');
    END LOOP;

    -- Forecast rows are the ones without an actual rate yet
    FOR f IN (SELECT forecast_date, method, predicted_rate
              FROM   delay_forecast
              WHERE  route_id IS NULL AND actual_rate IS NULL
              ORDER  BY forecast_date) LOOP
      IF NOT l_found THEN
        DBMS_OUTPUT.PUT_LINE('Forecast delay rate (' || f.method || '):');
        l_found := TRUE;
      END IF;
      DBMS_OUTPUT.PUT_LINE('  ' || TO_CHAR(f.forecast_date, 'DY DD-MON-YYYY', 'NLS_DATE_LANGUAGE=ENGLISH')
                           || '  ' || f.predicted_rate || '%');
    END LOOP;

    IF NOT l_found THEN
      DBMS_OUTPUT.PUT_LINE('No forecast yet: an admin or controller must run run_forecast.');
    END IF;
  END show_forecast;

  FUNCTION count_open_alerts RETURN NUMBER IS
    l_count NUMBER;
  BEGIN
    SELECT COUNT(*) INTO l_count FROM alerts WHERE status = 'OPEN';
    RETURN l_count;
  END count_open_alerts;

  PROCEDURE show_open_alerts (p_username IN VARCHAR2, p_limit IN NUMBER DEFAULT 10) IS
    -- Explicit cursor: the worst routes first (highest delay rate)
    CURSOR c_alerts IS
      SELECT a.alert_id, r.origin_code, r.dest_code, a.delay_rate, a.window_size, a.created_at
      FROM   alerts a
      JOIN   routes r ON r.route_id = a.route_id
      WHERE  a.status = 'OPEN'
      ORDER  BY a.delay_rate DESC, a.alert_id;
    l_shown NUMBER := 0;
  BEGIN
    -- Every active user may look; inactive or unknown accounts are blocked
    aerostate_security.check_access(p_username, 'ADMIN,CONTROLLER,AGENT');

    DBMS_OUTPUT.PUT_LINE('OPEN alerts: ' || count_open_alerts
                         || ' (showing the worst ' || p_limit || ')');
    FOR a IN c_alerts LOOP
      EXIT WHEN l_shown >= p_limit;
      l_shown := l_shown + 1;
      DBMS_OUTPUT.PUT_LINE('#' || a.alert_id || '  ' || a.origin_code || ' -> ' || a.dest_code
        || '  ' || a.delay_rate || '% delayed of ' || a.window_size
        || ' flights  (' || TO_CHAR(a.created_at, 'DD-MON-YYYY') || ')');
    END LOOP;
  END show_open_alerts;

END aerostate_api;
/
SHOW ERRORS
