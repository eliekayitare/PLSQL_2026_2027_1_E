-- =============================================================
-- Clean Water Access Tracker
-- File   : 08_pkg_app.sql
-- Purpose: One procedure for each user action (Option B).
--          Every action checks the user's role first (pkg_access),
--          then does the work and prints a clear result.
--
--   WATER_OFFICER : create_project, update_progress, close_project
--   ADMIN         : add_user, set_user_active
--   CITIZEN       : view_district (only their own district)
--   everyone      : show_flagged, show_alerts
--   ANALYST/ADMIN : show_history
--
-- Run   : SET SERVEROUTPUT ON
--         EXEC pkg_app.view_district(4);
--         EXEC pkg_app.create_project(2, 32, 'New tap Rutsiro', 300, 14, SYSDATE);
-- =============================================================
CREATE OR REPLACE PACKAGE pkg_app AS
  PROCEDURE create_project(p_user_id NUMBER, p_district_id NUMBER, p_title VARCHAR2,
                           p_families NUMBER, p_source_code NUMBER, p_start_date DATE);
  PROCEDURE update_progress(p_user_id NUMBER, p_project_id NUMBER, p_families_served NUMBER);
  PROCEDURE close_project(p_user_id NUMBER, p_project_id NUMBER);

  PROCEDURE add_user(p_admin_id NUMBER, p_username VARCHAR2, p_full_name VARCHAR2,
                     p_role_name VARCHAR2, p_district_id NUMBER DEFAULT NULL);
  PROCEDURE set_user_active(p_admin_id NUMBER, p_user_id NUMBER, p_active CHAR);

  PROCEDURE view_district(p_user_id NUMBER, p_district_id NUMBER DEFAULT NULL);
  PROCEDURE show_flagged(p_user_id NUMBER);
  PROCEDURE show_alerts(p_user_id NUMBER);
  PROCEDURE show_history(p_user_id NUMBER);

  FUNCTION count_open_projects(p_district_id NUMBER) RETURN NUMBER;
END pkg_app;
/

CREATE OR REPLACE PACKAGE BODY pkg_app AS

  FUNCTION count_open_projects(p_district_id NUMBER) RETURN NUMBER IS
    v_total NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_total
    FROM water_projects
    WHERE district_id = p_district_id
    AND status <> 'CLOSED';
    RETURN v_total;
  END count_open_projects;

  PROCEDURE create_project(p_user_id NUMBER, p_district_id NUMBER, p_title VARCHAR2,
                           p_families NUMBER, p_source_code NUMBER, p_start_date DATE) IS
    v_id NUMBER;
  BEGIN
    pkg_access.check_access(p_user_id, 'CREATE_PROJECT');
    pkg_rules.check_source(p_source_code);

    INSERT INTO water_projects (district_id, title, planned_source, families_to_serve,
                                start_date, created_by)
    VALUES (p_district_id, p_title, p_source_code, p_families, p_start_date, p_user_id)
    RETURNING project_id INTO v_id;

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Project ' || v_id || ' created: ' || p_title ||
                         ' (' || p_families || ' families).');
  END create_project;

  PROCEDURE update_progress(p_user_id NUMBER, p_project_id NUMBER, p_families_served NUMBER) IS
    v_target NUMBER;
    v_status VARCHAR2(12);
    e_not_found  EXCEPTION;
    e_too_many   EXCEPTION;
  BEGIN
    pkg_access.check_access(p_user_id, 'UPDATE_PROJECT');

    BEGIN
      SELECT families_to_serve INTO v_target
      FROM water_projects
      WHERE project_id = p_project_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE e_not_found;
    END;

    IF p_families_served IS NULL OR p_families_served < 0 OR p_families_served > v_target THEN
      RAISE e_too_many;
    END IF;

    UPDATE water_projects
    SET families_served = p_families_served
    WHERE project_id = p_project_id;

    SELECT status INTO v_status FROM water_projects WHERE project_id = p_project_id;
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('Project ' || p_project_id || ': ' || p_families_served || ' of ' ||
                         v_target || ' families served. Status: ' || v_status || '.');
  EXCEPTION
    WHEN e_not_found THEN
      RAISE_APPLICATION_ERROR(-20019, 'Project ' || p_project_id || ' does not exist.');
    WHEN e_too_many THEN
      RAISE_APPLICATION_ERROR(-20020,
        'Families served must be between 0 and ' || v_target || ' for project ' || p_project_id || '.');
  END update_progress;

  PROCEDURE close_project(p_user_id NUMBER, p_project_id NUMBER) IS
    v_count NUMBER;
    e_not_found EXCEPTION;
  BEGIN
    pkg_access.check_access(p_user_id, 'CLOSE_PROJECT');

    SELECT COUNT(*) INTO v_count FROM water_projects WHERE project_id = p_project_id;
    IF v_count = 0 THEN
      RAISE e_not_found;
    END IF;

    UPDATE water_projects
    SET status = 'CLOSED',
        end_date = SYSDATE,
        closed_by = p_user_id
    WHERE project_id = p_project_id;

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Project ' || p_project_id || ' is now CLOSED.');
  EXCEPTION
    WHEN e_not_found THEN
      RAISE_APPLICATION_ERROR(-20019, 'Project ' || p_project_id || ' does not exist.');
  END close_project;

  PROCEDURE add_user(p_admin_id NUMBER, p_username VARCHAR2, p_full_name VARCHAR2,
                     p_role_name VARCHAR2, p_district_id NUMBER DEFAULT NULL) IS
    v_role_id NUMBER;
    e_bad_role EXCEPTION;
  BEGIN
    pkg_access.check_access(p_admin_id, 'MANAGE_USERS');

    BEGIN
      SELECT role_id INTO v_role_id FROM roles WHERE role_name = UPPER(p_role_name);
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE e_bad_role;
    END;

    INSERT INTO app_users (username, full_name, role_id, district_id)
    VALUES (p_username, p_full_name, v_role_id, p_district_id);

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('User ' || p_username || ' added as ' || UPPER(p_role_name) || '.');
  EXCEPTION
    WHEN e_bad_role THEN
      RAISE_APPLICATION_ERROR(-20021,
        'Role ' || p_role_name || ' does not exist. Use CITIZEN, WATER_OFFICER, HEALTH_ANALYST or ADMIN.');
    WHEN DUP_VAL_ON_INDEX THEN
      RAISE_APPLICATION_ERROR(-20022, 'Username ' || p_username || ' is already taken.');
  END add_user;

  PROCEDURE set_user_active(p_admin_id NUMBER, p_user_id NUMBER, p_active CHAR) IS
    v_name VARCHAR2(30);
  BEGIN
    pkg_access.check_access(p_admin_id, 'MANAGE_USERS');

    UPDATE app_users
    SET is_active = p_active
    WHERE user_id = p_user_id
    RETURNING username INTO v_name;

    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20003, 'User ' || p_user_id || ' does not exist.');
    END IF;

    COMMIT;
    IF p_active = 'Y' THEN
      DBMS_OUTPUT.PUT_LINE('User ' || v_name || ' is now ACTIVE.');
    ELSE
      DBMS_OUTPUT.PUT_LINE('User ' || v_name || ' is now INACTIVE and cannot do any action.');
    END IF;
  END set_user_active;

  PROCEDURE view_district(p_user_id NUMBER, p_district_id NUMBER DEFAULT NULL) IS
    v_role      VARCHAR2(20);
    v_own       NUMBER;
    v_dist_id   NUMBER;
    v_d         districts%ROWTYPE;
    v_avg_min   NUMBER;
    v_treat_pct NUMBER;
  BEGIN
    pkg_access.check_access(p_user_id, 'VIEW_DISTRICT');

    SELECT r.role_name, u.district_id INTO v_role, v_own
    FROM app_users u JOIN roles r ON r.role_id = u.role_id
    WHERE u.user_id = p_user_id;

    IF v_role = 'CITIZEN' THEN
      v_dist_id := v_own;
    ELSE
      v_dist_id := p_district_id;
    END IF;

    pkg_rules.check_district(v_dist_id);

    SELECT * INTO v_d FROM districts WHERE district_id = v_dist_id;

    SELECT ROUND(AVG(minutes_to_water), 1),
           ROUND(100 * SUM(CASE WHEN treats_water = 'Y' THEN sample_weight ELSE 0 END)
                     / SUM(sample_weight), 1)
    INTO v_avg_min, v_treat_pct
    FROM households
    WHERE district_id = v_dist_id;

    DBMS_OUTPUT.PUT_LINE('========== ' || UPPER(v_d.district_name) || ' ==========');
    DBMS_OUTPUT.PUT_LINE('Homes surveyed            : ' || v_d.total_households);
    DBMS_OUTPUT.PUT_LINE('Homes using unsafe water  : ' || v_d.unsafe_water_pct || '%');
    DBMS_OUTPUT.PUT_LINE('Homes without good toilet : ' || v_d.no_toilet_pct || '%');
    DBMS_OUTPUT.PUT_LINE('Average minutes to water  : ' || v_avg_min);
    DBMS_OUTPUT.PUT_LINE('Homes that treat water    : ' || v_treat_pct || '%');
    IF v_d.is_flagged = 'Y' THEN
      DBMS_OUTPUT.PUT_LINE('Status                    : FLAGGED since ' || TO_CHAR(v_d.flagged_on, 'DD-MON-YYYY'));
    ELSE
      DBMS_OUTPUT.PUT_LINE('Status                    : not flagged');
    END IF;
    DBMS_OUTPUT.PUT_LINE('Open water projects       : ' || count_open_projects(v_dist_id));
  END view_district;

  PROCEDURE show_flagged(p_user_id NUMBER) IS
    CURSOR c_flagged IS
      SELECT district_id, district_name, unsafe_water_pct
      FROM districts
      WHERE is_flagged = 'Y'
      ORDER BY unsafe_water_pct DESC;
    v_projects NUMBER;
  BEGIN
    pkg_access.check_access(p_user_id, 'VIEW_DISTRICT');

    DBMS_OUTPUT.PUT_LINE(RPAD('DISTRICT', 14) || RPAD('UNSAFE %', 10) || 'OPEN PROJECTS');
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 37, '-'));

    FOR r IN c_flagged LOOP
      v_projects := count_open_projects(r.district_id);
      IF v_projects = 0 THEN
        DBMS_OUTPUT.PUT_LINE(RPAD(r.district_name, 14) || RPAD(r.unsafe_water_pct, 10) || '0  <-- NO PROJECT YET');
      ELSE
        DBMS_OUTPUT.PUT_LINE(RPAD(r.district_name, 14) || RPAD(r.unsafe_water_pct, 10) || v_projects);
      END IF;
    END LOOP;
  END show_flagged;

  PROCEDURE show_alerts(p_user_id NUMBER) IS
  BEGIN
    pkg_access.check_access(p_user_id, 'VIEW_DISTRICT');

    FOR a IN (SELECT alert_type, message, created_at
              FROM district_alerts
              ORDER BY created_at DESC) LOOP
      DBMS_OUTPUT.PUT_LINE(TO_CHAR(a.created_at, 'DD-MON HH24:MI') || '  [' ||
                           a.alert_type || ']  ' || a.message);
    END LOOP;
  END show_alerts;

  PROCEDURE show_history(p_user_id NUMBER) IS
  BEGIN
    pkg_access.check_access(p_user_id, 'RUN_REPORT');

    FOR h IN (SELECT done_at, done_by, action, table_name, record_id,
                     column_name, old_value, new_value
              FROM audit_log
              ORDER BY done_at DESC
              FETCH FIRST 20 ROWS ONLY) LOOP
      DBMS_OUTPUT.PUT_LINE(TO_CHAR(h.done_at, 'DD-MON HH24:MI') || '  ' ||
                           RPAD(h.done_by, 10) || RPAD(h.action, 8) ||
                           h.table_name || ' ' || h.record_id || ' ' ||
                           h.column_name || ': ' || h.old_value || ' -> ' || h.new_value);
    END LOOP;
  END show_history;

END pkg_app;
/