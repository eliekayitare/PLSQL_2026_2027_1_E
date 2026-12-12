===============================================================================
-- 04_users_roles_access.sql   Requirement 4: users, roles and access
-- Every action below starts by checking the caller in PL/SQL:
--   1. user exists            (ORA-20007)
--   2. account is ACTIVE      (ORA-20008)  an inactive account can do nothing
--   3. role is allowed        (ORA-20003)
--   4. planner own agency     (ORA-20006)
===============================================================================

CREATE SEQUENCE seq_app_user START WITH 100 NOCACHE;

CREATE OR REPLACE PACKAGE pkg_actions AS
  e_invalid_input EXCEPTION; PRAGMA EXCEPTION_INIT(e_invalid_input, -20013);
  e_duplicate     EXCEPTION; PRAGMA EXCEPTION_INIT(e_duplicate,     -20014);
  e_self_lockout  EXCEPTION; PRAGMA EXCEPTION_INIT(e_self_lockout,  -20015);

  -- Administrator
  PROCEDURE create_user(p_admin_id NUMBER, p_user_name VARCHAR2, p_role VARCHAR2,p_agency_id VARCHAR2 DEFAULT NULL);
  PROCEDURE set_user_status(p_admin_id NUMBER, p_user_id NUMBER, p_status VARCHAR2);
  PROCEDURE read_audit_history(p_admin_id NUMBER, p_rows NUMBER DEFAULT 20);

  -- Agency Planner (own agency only)
  PROCEDURE add_route(p_user_id NUMBER, p_route_id VARCHAR2, p_agency_id VARCHAR2, p_route_name VARCHAR2);
  PROCEDURE update_route_name(p_user_id NUMBER, p_route_id VARCHAR2, p_route_name VARCHAR2);
  PROCEDURE add_trip(p_user_id NUMBER, p_trip_id VARCHAR2, p_route_id VARCHAR2, p_service_id VARCHAR2,p_headsign VARCHAR2 DEFAULT NULL, p_direction NUMBER DEFAULT 0);
  PROCEDURE add_frequency(p_user_id NUMBER, p_trip_id VARCHAR2, p_start_secs NUMBER,p_end_secs NUMBER, p_headway_secs NUMBER);
  PROCEDURE update_headway(p_user_id NUMBER, p_trip_id VARCHAR2, p_start_secs NUMBER, p_new_headway NUMBER);

  -- Regulator Officer and Administrator
  PROCEDURE compliance_report(p_user_id NUMBER);

  -- All active roles (read only)
  PROCEDURE search_routes(p_user_id NUMBER, p_text VARCHAR2);
  PROCEDURE next_bus(p_user_id NUMBER, p_stop_id VARCHAR2, p_after_secs NUMBER);
  PROCEDURE show_fare(p_user_id NUMBER, p_route_id VARCHAR2);
END pkg_actions;
/

CREATE OR REPLACE PACKAGE BODY pkg_actions AS

  c_all_roles CONSTANT VARCHAR2(100) := 'Administrator,Agency Planner,Regulator Officer,Commuter';

  -- ---- private helpers ------------------------------------------------
  PROCEDURE require_any(p_user_id NUMBER, p_roles VARCHAR2) IS
    l_role App_user.Role%TYPE := pkg_rules.get_role(p_user_id);   -- also stops inactive users
  BEGIN
    IF INSTR(',' || p_roles || ',', ',' || l_role || ',') = 0 THEN
      RAISE_APPLICATION_ERROR(-20003, 'Access denied: role "' || l_role ||
        '" cannot do this action. Allowed: ' || REPLACE(p_roles, ',', ', ') || '.');
    END IF;
  END;

  FUNCTION route_agency(p_route_id VARCHAR2) RETURN VARCHAR2 IS
    l_agency Route.Agency_id%TYPE;
  BEGIN
    SELECT Agency_id INTO l_agency FROM Route WHERE Route_id = p_route_id;
    RETURN l_agency;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20009, 'Route ' || p_route_id || ' does not exist.');
  END;

  FUNCTION trip_agency(p_trip_id VARCHAR2) RETURN VARCHAR2 IS
    l_agency Route.Agency_id%TYPE;
  BEGIN
    SELECT r.Agency_id INTO l_agency
    FROM Trip t JOIN Route r ON r.Route_id = t.Route_id
    WHERE t.Trip_id = p_trip_id;
    RETURN l_agency;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20009, 'Trip ' || p_trip_id || ' does not exist.');
  END;

  FUNCTION fmt_time(p_secs NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN TO_CHAR(TRUNC(p_secs / 3600), 'FM00') || ':' || TO_CHAR(TRUNC(MOD(p_secs, 3600) / 60), 'FM00');
  END;

  -- ---- Administrator --------------------------------------------------
  PROCEDURE create_user(p_admin_id NUMBER, p_user_name VARCHAR2, p_role VARCHAR2,
                        p_agency_id VARCHAR2 DEFAULT NULL) IS
    l_n  NUMBER;
    l_id NUMBER;
  BEGIN
    require_any(p_admin_id, 'Administrator');
    IF p_user_name IS NULL THEN
      RAISE_APPLICATION_ERROR(-20013, 'User name is required.');
    END IF;
    IF p_role IS NULL OR p_role NOT IN ('Administrator', 'Agency Planner', 'Regulator Officer', 'Commuter') THEN
      RAISE_APPLICATION_ERROR(-20013, 'Invalid role "' || p_role ||
        '". Use Administrator, Agency Planner, Regulator Officer or Commuter.');
    END IF;
    IF p_role = 'Agency Planner' THEN
      IF p_agency_id IS NULL THEN
        RAISE_APPLICATION_ERROR(-20013, 'An Agency Planner must belong to an agency.');
      END IF;
      SELECT COUNT(*) INTO l_n FROM Agency WHERE Agency_id = p_agency_id;
      IF l_n = 0 THEN
        RAISE_APPLICATION_ERROR(-20009, 'Agency ' || p_agency_id || ' does not exist.');
      END IF;
    END IF;

    l_id := seq_app_user.NEXTVAL;
    BEGIN
      INSERT INTO App_user (User_id, User_name, Role, Agency_id, Status)
      VALUES (l_id, p_user_name, p_role, p_agency_id, 'ACTIVE');
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN
        RAISE_APPLICATION_ERROR(-20014, 'User name "' || p_user_name || '" is already used.');
    END;
    pkg_rules.log_audit('APP_USER', TO_CHAR(l_id), 'INSERT', NULL, p_role || '/' || p_user_name, TO_CHAR(p_admin_id));
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('User created: id ' || l_id || ', ' || p_user_name || ', ' || p_role || '.');
  END create_user;

  PROCEDURE set_user_status(p_admin_id NUMBER, p_user_id NUMBER, p_status VARCHAR2) IS
    l_new VARCHAR2(10) := UPPER(TRIM(p_status));
    l_old App_user.Status%TYPE;
  BEGIN
    require_any(p_admin_id, 'Administrator');
    IF l_new NOT IN ('ACTIVE', 'INACTIVE') THEN
      RAISE_APPLICATION_ERROR(-20013, 'Status must be ACTIVE or INACTIVE (got "' || p_status || '").');
    END IF;
    IF p_admin_id = p_user_id AND l_new = 'INACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20015, 'You cannot deactivate your own account.');
    END IF;
    BEGIN
      SELECT Status INTO l_old FROM App_user WHERE User_id = p_user_id FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20009, 'User ' || p_user_id || ' does not exist.');
    END;
    UPDATE App_user SET Status = l_new WHERE User_id = p_user_id;
    pkg_rules.log_audit('APP_USER', TO_CHAR(p_user_id), 'STATUS', l_old, l_new, TO_CHAR(p_admin_id));
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('User ' || p_user_id || ': ' || l_old || ' -> ' || l_new || '.');
  END set_user_status;

  PROCEDURE read_audit_history(p_admin_id NUMBER, p_rows NUMBER DEFAULT 20) IS
  BEGIN
    require_any(p_admin_id, 'Administrator');
    DBMS_OUTPUT.PUT_LINE('=== AUDIT HISTORY (latest first) ===');
    FOR rec IN (SELECT * FROM (
                  SELECT Log_id, Table_name, Record_key, Action, Old_value, New_value, Changed_by,
                         TO_CHAR(Changed_at, 'YYYY-MM-DD HH24:MI:SS') AS changed_time
                  FROM Audit_log ORDER BY Log_id DESC)
                WHERE ROWNUM <= p_rows) LOOP
      DBMS_OUTPUT.PUT_LINE(rec.changed_time || ' | user ' || rec.Changed_by || ' | ' || rec.Action || ' ' ||
                           rec.Table_name || ' ' || rec.Record_key || ' | ' ||
                           NVL(rec.Old_value, '-') || ' -> ' || NVL(rec.New_value, '-'));
    END LOOP;
  END read_audit_history;

  -- ---- Agency Planner -------------------------------------------------
  PROCEDURE add_route(p_user_id NUMBER, p_route_id VARCHAR2, p_agency_id VARCHAR2, p_route_name VARCHAR2) IS
  BEGIN
    require_any(p_user_id, 'Agency Planner');
    pkg_rules.require_own_agency(p_user_id, p_agency_id);
    IF p_route_id IS NULL THEN
      RAISE_APPLICATION_ERROR(-20013, 'Route id is required.');
    END IF;
    BEGIN
      INSERT INTO Route (Route_id, Agency_id, Route_name) VALUES (p_route_id, p_agency_id, p_route_name);
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN
        RAISE_APPLICATION_ERROR(-20014, 'Route ' || p_route_id || ' already exists.');
    END;
    pkg_rules.log_audit('ROUTE', p_route_id, 'INSERT', NULL, p_route_name, TO_CHAR(p_user_id));
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Route ' || p_route_id || ' added.');
  END add_route;

  PROCEDURE update_route_name(p_user_id NUMBER, p_route_id VARCHAR2, p_route_name VARCHAR2) IS
    l_old Route.Route_name%TYPE;
  BEGIN
    require_any(p_user_id, 'Agency Planner');
    pkg_rules.require_own_agency(p_user_id, route_agency(p_route_id));
    SELECT Route_name INTO l_old FROM Route WHERE Route_id = p_route_id FOR UPDATE;
    UPDATE Route SET Route_name = p_route_name WHERE Route_id = p_route_id;
    pkg_rules.log_audit('ROUTE', p_route_id, 'UPDATE', l_old, p_route_name, TO_CHAR(p_user_id));
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Route ' || p_route_id || ' renamed.');
  END update_route_name;

  PROCEDURE add_trip(p_user_id NUMBER, p_trip_id VARCHAR2, p_route_id VARCHAR2, p_service_id VARCHAR2,
                     p_headsign VARCHAR2 DEFAULT NULL, p_direction NUMBER DEFAULT 0) IS
    l_n NUMBER;
  BEGIN
    require_any(p_user_id, 'Agency Planner');
    pkg_rules.require_own_agency(p_user_id, route_agency(p_route_id));   -- rule 1: route must exist
    SELECT COUNT(*) INTO l_n FROM Service_Calender WHERE Service_id = p_service_id;
    IF l_n = 0 THEN
      RAISE_APPLICATION_ERROR(-20009, 'Service ' || p_service_id || ' does not exist.');
    END IF;
    BEGIN
      INSERT INTO Trip (Trip_id, Route_id, Service_id, Headsign, Direction_id)
      VALUES (p_trip_id, p_route_id, p_service_id, p_headsign, p_direction);   -- trigger enforces rule 5
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN
        RAISE_APPLICATION_ERROR(-20014, 'Trip ' || p_trip_id || ' already exists.');
    END;
    pkg_rules.log_audit('TRIP', p_trip_id, 'INSERT', NULL, p_route_id || '/' || p_service_id, TO_CHAR(p_user_id));
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Trip ' || p_trip_id || ' added.');
  END add_trip;

  PROCEDURE add_frequency(p_user_id NUMBER, p_trip_id VARCHAR2, p_start_secs NUMBER,
                          p_end_secs NUMBER, p_headway_secs NUMBER) IS
  BEGIN
    require_any(p_user_id, 'Agency Planner');
    pkg_rules.require_own_agency(p_user_id, trip_agency(p_trip_id));
    BEGIN
      INSERT INTO Frequency (Trip_id, Start_secs, End_secs, Headway_secs)
      VALUES (p_trip_id, p_start_secs, p_end_secs, p_headway_secs);          -- trigger enforces rule 3
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN
        RAISE_APPLICATION_ERROR(-20014, 'Trip ' || p_trip_id || ' already has a window starting at ' || fmt_time(p_start_secs) || '.');
    END;
    pkg_rules.log_audit('FREQUENCY', p_trip_id || '/' || p_start_secs, 'INSERT', NULL,
                        p_start_secs || '-' || p_end_secs || ' every ' || p_headway_secs || 's', TO_CHAR(p_user_id));
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Frequency window added for trip ' || p_trip_id || '.');
  END add_frequency;

  PROCEDURE update_headway(p_user_id NUMBER, p_trip_id VARCHAR2, p_start_secs NUMBER, p_new_headway NUMBER) IS
    l_old Frequency.Headway_secs%TYPE;
  BEGIN
    require_any(p_user_id, 'Agency Planner');
    pkg_rules.require_own_agency(p_user_id, trip_agency(p_trip_id));
    BEGIN
      SELECT Headway_secs INTO l_old FROM Frequency
      WHERE Trip_id = p_trip_id AND Start_secs = p_start_secs FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20009, 'Trip ' || p_trip_id || ' has no window starting at ' || p_start_secs || ' seconds.');
    END;
    UPDATE Frequency SET Headway_secs = p_new_headway
    WHERE Trip_id = p_trip_id AND Start_secs = p_start_secs;                  -- trigger enforces rule 3
    pkg_rules.log_audit('FREQUENCY', p_trip_id || '/' || p_start_secs, 'UPDATE',
                        TO_CHAR(l_old), TO_CHAR(p_new_headway), TO_CHAR(p_user_id));
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Headway of trip ' || p_trip_id || ' changed from ' || l_old || ' to ' || p_new_headway || ' seconds.');
  END update_headway;

  -- ---- Regulator Officer and Administrator ----------------------------
  PROCEDURE compliance_report(p_user_id NUMBER) IS
    l_no_fare NUMBER;
    l_expired NUMBER;
    l_pending NUMBER;
  BEGIN
    require_any(p_user_id, 'Regulator Officer,Administrator');
    SELECT COUNT(*) INTO l_no_fare FROM Route r
    WHERE NOT EXISTS (SELECT 1 FROM Fare_rule f WHERE f.Route_id = r.Route_id);
    SELECT COUNT(*) INTO l_expired FROM Service_Calender WHERE End_date < TRUNC(SYSDATE);
    SELECT COUNT(*) INTO l_pending FROM Fare_change_request WHERE Status = 'PENDING';

    DBMS_OUTPUT.PUT_LINE('=== COMPLIANCE REPORT ===');
    DBMS_OUTPUT.PUT_LINE('Routes with no fare rule : ' || l_no_fare);
    FOR rec IN (SELECT * FROM (
                  SELECT r.Route_id, r.Route_name FROM Route r
                  WHERE NOT EXISTS (SELECT 1 FROM Fare_rule f WHERE f.Route_id = r.Route_id)
                  ORDER BY r.Route_id)
                WHERE ROWNUM <= 10) LOOP
      DBMS_OUTPUT.PUT_LINE('   ' || rec.Route_id || '  ' || rec.Route_name);
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Expired services         : ' || l_expired);
    DBMS_OUTPUT.PUT_LINE('Fare requests pending    : ' || l_pending);
  END compliance_report;

  -- ---- All active roles (read only) -----------------------------------
  PROCEDURE search_routes(p_user_id NUMBER, p_text VARCHAR2) IS
    l_found NUMBER := 0;
  BEGIN
    require_any(p_user_id, c_all_roles);
    FOR rec IN (SELECT * FROM (
                  SELECT r.Route_id, r.Route_name, a.Agency_name
                  FROM Route r JOIN Agency a ON a.Agency_id = r.Agency_id
                  WHERE UPPER(r.Route_name) LIKE '%' || UPPER(p_text) || '%'
                     OR UPPER(r.Route_id)   LIKE '%' || UPPER(p_text) || '%'
                  ORDER BY r.Route_id)
                WHERE ROWNUM <= 20) LOOP
      DBMS_OUTPUT.PUT_LINE(rec.Route_id || ' | ' || rec.Route_name || ' | ' || rec.Agency_name);
      l_found := l_found + 1;
    END LOOP;
    IF l_found = 0 THEN
      DBMS_OUTPUT.PUT_LINE('No route found for "' || p_text || '".');
    END IF;
  END search_routes;

  PROCEDURE next_bus(p_user_id NUMBER, p_stop_id VARCHAR2, p_after_secs NUMBER) IS
    l_n     NUMBER;
    l_found NUMBER := 0;
  BEGIN
    require_any(p_user_id, c_all_roles);
    SELECT COUNT(*) INTO l_n FROM Stop WHERE Stop_id = p_stop_id;
    IF l_n = 0 THEN
      RAISE_APPLICATION_ERROR(-20009, 'Stop ' || p_stop_id || ' does not exist.');
    END IF;
    DBMS_OUTPUT.PUT_LINE('Next buses at stop ' || p_stop_id || ' after ' || fmt_time(p_after_secs) || ':');
    FOR rec IN (SELECT * FROM (
                  SELECT st.Departure_secs, t.Trip_id, r.Route_name
                  FROM Stop_Time st
                  JOIN Trip  t ON t.Trip_id  = st.Trip_id
                  JOIN Route r ON r.Route_id = t.Route_id
                  WHERE st.Stop_id = p_stop_id AND st.Departure_secs >= p_after_secs
                  ORDER BY st.Departure_secs)
                WHERE ROWNUM <= 5) LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || fmt_time(rec.Departure_secs) || '  ' || rec.Route_name || '  (trip ' || rec.Trip_id || ')');
      l_found := l_found + 1;
    END LOOP;
    IF l_found = 0 THEN
      DBMS_OUTPUT.PUT_LINE('  No later bus found.');
    END IF;
  END next_bus;

  PROCEDURE show_fare(p_user_id NUMBER, p_route_id VARCHAR2) IS
    l_found NUMBER := 0;
  BEGIN
    require_any(p_user_id, c_all_roles);
    FOR rec IN (SELECT fa.Fare_id, fa.Price, fa.Currency
                FROM Fare_rule fr JOIN Fare_Attribute fa ON fa.Fare_id = fr.Fare_id
                WHERE fr.Route_id = p_route_id ORDER BY fa.Fare_id) LOOP
      DBMS_OUTPUT.PUT_LINE('Route ' || p_route_id || ': fare ' || rec.Fare_id || ' = ' || rec.Price || ' ' || rec.Currency);
      l_found := l_found + 1;
    END LOOP;
    IF l_found = 0 THEN
      DBMS_OUTPUT.PUT_LINE('Route ' || p_route_id || ' has no fare.');
    END IF;
  END show_fare;

END pkg_actions;
/
SHOW ERRORS PACKAGE BODY PKG_ACTIONS;
    
--TESTS
SET SERVEROUTPUT ON;
 BEGIN
 BEGIN pkg_actions.add_route(4, 'R9', 'A1', 'x');          EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('commuter adds route: '||SQLERRM); END;
BEGIN pkg_actions.add_route(5, 'R9', 'A1', 'x');          EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('inactive planner: '||SQLERRM); END;
BEGIN pkg_actions.add_route(2, 'R9', 'A2', 'x');          EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('other agency: '||SQLERRM); END;
BEGIN pkg_actions.create_user(2, 'bob', 'Commuter');      EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('planner creates user: '||SQLERRM); END;
BEGIN pkg_actions.set_user_status(1, 1, 'INACTIVE');      EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('self lockout: '||SQLERRM); END;
BEGIN pkg_actions.read_audit_history(3);                  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('regulator reads audit: '||SQLERRM); END;
BEGIN pkg_actions.search_routes(999, 'test');             EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('unknown user: '||SQLERRM); END;
END;
 /
 