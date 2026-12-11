-- =====================================================================
-- 18_pkg_app.sql        
-- =====================================================================

set SERVEROUTPUT on
CREATE OR REPLACE TRIGGER trg_audit_users
AFTER INSERT OR UPDATE OF status, role_id ON app_users
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value)
    VALUES (pkg_security.g_user_id, 'CREATE_USER', 'APP_USERS', :NEW.user_id, NULL,
            :NEW.username || ': ' || :NEW.status || ', role ' || :NEW.role_id);
  ELSE
    INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value)
    VALUES (pkg_security.g_user_id, 'CHANGE_USER', 'APP_USERS', :NEW.user_id,
            :OLD.username || ': ' || :OLD.status || ', role ' || :OLD.role_id,
            :NEW.username || ': ' || :NEW.status || ', role ' || :NEW.role_id);
  END IF;
END trg_audit_users;
/

CREATE OR REPLACE PACKAGE pkg_app AS
  PROCEDURE help            (p_user_id IN NUMBER);
  -- everybody
  PROCEDURE show_sector     (p_user_id IN NUMBER, p_sector_name IN VARCHAR2);
  PROCEDURE area_report     (p_user_id IN NUMBER, p_area_id IN NUMBER);
  PROCEDURE follow_area     (p_user_id IN NUMBER, p_area_id IN NUMBER);
  PROCEDURE my_areas        (p_user_id IN NUMBER);
  -- environment officer
  PROCEDURE open_alerts     (p_user_id IN NUMBER, p_max IN NUMBER DEFAULT 10);
  PROCEDURE ack_alert       (p_user_id IN NUMBER, p_alert_id IN NUMBER);
  PROCEDURE close_alert     (p_user_id IN NUMBER, p_alert_id IN NUMBER);
  PROCEDURE set_threshold   (p_user_id IN NUMBER, p_level IN NUMBER, p_new_min IN NUMBER);
  -- sensor technician
  PROCEDURE load_report     (p_user_id IN NUMBER);
  PROCEDURE rejects_report  (p_user_id IN NUMBER, p_run_id IN NUMBER DEFAULT NULL);
  PROCEDURE sensors         (p_user_id IN NUMBER);
  PROCEDURE flag_sensor     (p_user_id IN NUMBER, p_sensor_id IN NUMBER, p_status IN VARCHAR2);
  -- administrator
  PROCEDURE list_users      (p_user_id IN NUMBER);
  PROCEDURE create_user     (p_admin_id IN NUMBER, p_username IN VARCHAR2, p_full_name IN VARCHAR2, p_role_name IN VARCHAR2);
  PROCEDURE change_role     (p_admin_id IN NUMBER, p_user_id IN NUMBER, p_role_name IN VARCHAR2);
  PROCEDURE set_user_status (p_admin_id IN NUMBER, p_user_id IN NUMBER, p_status IN VARCHAR2);
END pkg_app;
/

CREATE OR REPLACE PACKAGE BODY pkg_app AS

  PROCEDURE title (p_text IN VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(p_text);
    DBMS_OUTPUT.PUT_LINE(RPAD('=', LENGTH(p_text), '='));
  END title;

 
  PROCEDURE menu_line (p_user_id IN NUMBER, p_action IN VARCHAR2, p_text IN VARCHAR2) IS
  BEGIN
    IF pkg_security.can_do(p_user_id, p_action) THEN
      DBMS_OUTPUT.PUT_LINE('   ' || p_text);
    END IF;
  END menu_line;


  PROCEDURE help (p_user_id IN NUMBER) IS
    v_name  app_users.full_name%TYPE;
    v_role  roles.role_name%TYPE;
  BEGIN
    pkg_security.check_access(p_user_id, 'VIEW_AIR_QUALITY');
    SELECT u.full_name, r.role_name
      INTO v_name, v_role
      FROM app_users u JOIN roles r ON r.role_id = u.role_id
     WHERE u.user_id = p_user_id;

    title('Menu for ' || v_name || ' (user ' || p_user_id || ', role ' || v_role || ')');
    DBMS_OUTPUT.PUT_LINE('Run each line with EXEC. Write your own user number as the first value.');
    menu_line(p_user_id, 'VIEW_AIR_QUALITY', q'[pkg_app.show_sector(my_id, 'Kacyiru');        air quality of a sector]');
    menu_line(p_user_id, 'VIEW_AIR_QUALITY', q'[pkg_app.area_report(my_id, area_id);          now, and what to expect tomorrow]');
    menu_line(p_user_id, 'SUBSCRIBE_ALERTS', q'[pkg_app.follow_area(my_id, area_id);          follow an area]');
    menu_line(p_user_id, 'MY_AREAS',         q'[pkg_app.my_areas(my_id);                      the areas you follow]');
    menu_line(p_user_id, 'LIST_ALERTS',      q'[pkg_app.open_alerts(my_id, 10);               the worst open alerts]');
    menu_line(p_user_id, 'ACK_ALERT',        q'[pkg_app.ack_alert(my_id, alert_id);           acknowledge an alert]');
    menu_line(p_user_id, 'CLOSE_ALERT',      q'[pkg_app.close_alert(my_id, alert_id);         close an acknowledged alert]');
    menu_line(p_user_id, 'EDIT_THRESHOLD',   q'[pkg_app.set_threshold(my_id, level, pm25);    change where an air quality level starts]');
    menu_line(p_user_id, 'LOAD_REPORT',      q'[pkg_app.load_report(my_id);                   the report of the latest data load]');
    menu_line(p_user_id, 'VIEW_REJECTS',     q'[pkg_app.rejects_report(my_id);                the rejected readings, by reason, with examples]');
    menu_line(p_user_id, 'VIEW_SENSORS',     q'[pkg_app.sensors(my_id);                       the sensors and their status]');
    menu_line(p_user_id, 'FLAG_SENSOR',      q'[pkg_app.flag_sensor(my_id, sensor_id, 'FAULTY');   mark a sensor faulty or ACTIVE]');
    menu_line(p_user_id, 'LIST_USERS',       q'[pkg_app.list_users(my_id);                    all users and roles]');
    menu_line(p_user_id, 'CREATE_USER',      q'[pkg_app.create_user(my_id, 'name', 'Full Name', 'CITIZEN');   create an account]');
    menu_line(p_user_id, 'CHANGE_ROLE',      q'[pkg_app.change_role(my_id, user_id, 'ENV_OFFICER');           change a role]');
    menu_line(p_user_id, 'MANAGE_USERS',     q'[pkg_app.set_user_status(my_id, user_id, 'INACTIVE');          activate or deactivate]');
  END help;


  PROCEDURE show_sector (p_user_id IN NUMBER, p_sector_name IN VARCHAR2) IS
    v_found  NUMBER := 0;
  BEGIN
    pkg_security.check_access(p_user_id, 'VIEW_AIR_QUALITY');

    FOR s IN (SELECT sector_name, district_name, readings, areas, avg_pm25, pct_above_who
                FROM v_q1_sector_pollution
               WHERE UPPER(sector_name) = UPPER(TRIM(p_sector_name))) LOOP
      v_found := v_found + 1;
      title('Air quality in ' || s.sector_name || ' (' || s.district_name || ')');
      DBMS_OUTPUT.PUT_LINE('Readings ............. ' || TO_CHAR(s.readings, 'FM999,999,990') || ' in ' || s.areas || ' map areas');
      DBMS_OUTPUT.PUT_LINE('Average PM2.5 ........ ' || s.avg_pm25 || ' ug/m3');
      DBMS_OUTPUT.PUT_LINE('Above WHO guideline .. ' || s.pct_above_who || '% of readings (guideline: 15 ug/m3)');
      FOR c IN (SELECT category_name, health_advice
                  FROM aqi_categories
                 WHERE category_id = pkg_aqi.category_of(s.avg_pm25)) LOOP
        DBMS_OUTPUT.PUT_LINE('Level on average ..... ' || c.category_name);
        DBMS_OUTPUT.PUT_LINE('Advice ............... ' || c.health_advice);
      END LOOP;
      DBMS_OUTPUT.PUT_LINE('Worst hours of the day (Kigali time):');
      FOR h IN (SELECT EXTRACT(HOUR FROM x.hour_start) AS hr, ROUND(AVG(x.avg_pm25), 1) AS avg_pm
                  FROM hourly_area_stats x
                  JOIN grid_areas a ON a.area_id = x.area_id
                  JOIN sectors t    ON t.sector_code = a.sector_code
                 WHERE t.sector_name = s.sector_name
                   AND t.district_name = s.district_name
                   AND x.confidence = 'NORMAL'
                 GROUP BY EXTRACT(HOUR FROM x.hour_start)
                 ORDER BY 2 DESC
                 FETCH FIRST 3 ROWS ONLY) LOOP
        DBMS_OUTPUT.PUT_LINE('   ' || LPAD(h.hr, 2, '0') || ':00   ' || h.avg_pm || ' ug/m3');
      END LOOP;
    END LOOP;

    IF v_found = 0 THEN
      RAISE_APPLICATION_ERROR(-20004, 'Sector ''' || p_sector_name || ''' was not found. Try for example Kacyiru, Remera or Kimironko.');
    END IF;
  END show_sector;


  PROCEDURE area_report (p_user_id IN NUMBER, p_area_id IN NUMBER) IS
  BEGIN
    pkg_security.check_access(p_user_id, 'VIEW_AIR_QUALITY');
    title('Air quality report for area ' || p_area_id);
    DBMS_OUTPUT.PUT_LINE('Latest measured hour: ' || pkg_aqi.advice_for_area(p_area_id));
    DBMS_OUTPUT.PUT_LINE(' ');
    pkg_predict.warn_area(p_user_id, p_area_id);
  END area_report;


  PROCEDURE follow_area (p_user_id IN NUMBER, p_area_id IN NUMBER) IS
  BEGIN
    pkg_alerts.subscribe(p_user_id, p_area_id);
  END follow_area;


  PROCEDURE my_areas (p_user_id IN NUMBER) IS
    v_n  NUMBER := 0;
  BEGIN
    pkg_security.check_access(p_user_id, 'MY_AREAS');
    title('Areas you follow');
    FOR r IN (SELECT sub.area_id,
                     NVL(s.sector_name, '?')   AS sector_name,
                     NVL(s.district_name, '?') AS district_name,
                     TO_CHAR(sub.created_at, 'DD-MON-YYYY') AS since
                FROM alert_subscriptions sub
                JOIN grid_areas a   ON a.area_id = sub.area_id
                LEFT JOIN sectors s ON s.sector_code = a.sector_code
               WHERE sub.user_id = p_user_id
               ORDER BY sub.created_at) LOOP
      v_n := v_n + 1;
      DBMS_OUTPUT.PUT_LINE('   area ' || RPAD(r.area_id, 8) || RPAD(r.sector_name, 18) || RPAD(r.district_name, 14) || 'since ' || r.since);
    END LOOP;
    IF v_n = 0 THEN
      DBMS_OUTPUT.PUT_LINE('   You do not follow any area yet. Use pkg_app.follow_area(my_id, area_id).');
    END IF;
  END my_areas;


  PROCEDURE open_alerts (p_user_id IN NUMBER, p_max IN NUMBER DEFAULT 10) IS
    v_total  NUMBER;
  BEGIN
    pkg_security.check_access(p_user_id, 'LIST_ALERTS');
    SELECT COUNT(*) INTO v_total FROM alerts WHERE status <> 'CLOSED';
    title(v_total || ' alerts are not closed. The ' || p_max || ' worst:');
    DBMS_OUTPUT.PUT_LINE(RPAD('ID', 7) || RPAD('AREA', 8) || RPAD('SECTOR', 18) || RPAD('LEVEL', 32) ||
                         RPAD('PM2.5', 8) || RPAD('SOURCE', 11) || 'STATUS');
    FOR r IN (SELECT al.alert_id, al.area_id, NVL(s.sector_name, '?') AS sector_name,
                     c.category_name, al.avg_pm25, al.source, al.status
                FROM alerts al
                JOIN aqi_categories c ON c.category_id = al.category_id
                JOIN grid_areas a     ON a.area_id     = al.area_id
                LEFT JOIN sectors s   ON s.sector_code = a.sector_code
               WHERE al.status <> 'CLOSED'
               ORDER BY al.avg_pm25 DESC
               FETCH FIRST p_max ROWS ONLY) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.alert_id, 7) || RPAD(r.area_id, 8) || RPAD(SUBSTR(r.sector_name, 1, 17), 18) ||
                           RPAD(r.category_name, 32) || RPAD(TO_CHAR(r.avg_pm25, 'FM990.0'), 8) ||
                           RPAD(r.source, 11) || r.status);
    END LOOP;
  END open_alerts;


  PROCEDURE ack_alert (p_user_id IN NUMBER, p_alert_id IN NUMBER) IS
  BEGIN
    pkg_alerts.acknowledge_alert(p_user_id, p_alert_id);
  END ack_alert;


  PROCEDURE close_alert (p_user_id IN NUMBER, p_alert_id IN NUMBER) IS
  BEGIN
    pkg_alerts.close_alert(p_user_id, p_alert_id);
  END close_alert;


  PROCEDURE set_threshold (p_user_id IN NUMBER, p_level IN NUMBER, p_new_min IN NUMBER) IS
    v_category  aqi_categories.category_id%TYPE;
  BEGIN
    pkg_security.check_access(p_user_id, 'EDIT_THRESHOLD');
    BEGIN
      SELECT category_id INTO v_category FROM aqi_categories WHERE alert_level = p_level;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20004, 'There is no level ' || p_level || '. The levels go from 1 to 6.');
    END;
    pkg_stats.change_threshold(p_user_id, v_category, p_new_min);
  END set_threshold;


  PROCEDURE load_report (p_user_id IN NUMBER) IS
    v_n  NUMBER := 0;
  BEGIN
    pkg_security.check_access(p_user_id, 'LOAD_REPORT');
    FOR r IN (SELECT lr.run_id, lr.started_at, u.username, lr.status,
                     lr.rows_read, lr.rows_loaded, lr.rows_rejected, lr.rows_flagged,
                     ROUND((CAST(lr.finished_at AS DATE) - CAST(lr.started_at AS DATE)) * 86400) AS seconds
                FROM load_runs lr
                JOIN app_users u ON u.user_id = lr.started_by
               WHERE lr.run_id = (SELECT MAX(run_id) FROM load_runs)) LOOP
      v_n := v_n + 1;
      title('Load report, run ' || r.run_id);
      DBMS_OUTPUT.PUT_LINE('Started ......... ' || TO_CHAR(r.started_at, 'DD-MON-YYYY HH24:MI') || ' by ' || r.username);
      DBMS_OUTPUT.PUT_LINE('Status .......... ' || r.status || ' (' || r.seconds || ' seconds)');
      DBMS_OUTPUT.PUT_LINE('Rows read ....... ' || TO_CHAR(r.rows_read, 'FM999,999,990'));
      DBMS_OUTPUT.PUT_LINE('Rows loaded ..... ' || TO_CHAR(r.rows_loaded, 'FM999,999,990'));
      DBMS_OUTPUT.PUT_LINE('   flagged ...... ' || TO_CHAR(r.rows_flagged, 'FM999,999,990') || ' (loaded, but PM2.5 above ' || pkg_rules.c_flag_pm25 || ')');
      DBMS_OUTPUT.PUT_LINE('Rows rejected ... ' || TO_CHAR(r.rows_rejected, 'FM999,999,990'));
    END LOOP;
    IF v_n = 0 THEN
      DBMS_OUTPUT.PUT_LINE('No load has been run yet.');
    END IF;
  END load_report;


  PROCEDURE rejects_report (p_user_id IN NUMBER, p_run_id IN NUMBER DEFAULT NULL) IS
    v_run  load_runs.run_id%TYPE;
  BEGIN
    pkg_security.check_access(p_user_id, 'VIEW_REJECTS');
    v_run := NVL(p_run_id, 0);
    IF v_run = 0 THEN
      SELECT MAX(run_id) INTO v_run FROM load_runs WHERE status = 'SUCCESS';
    END IF;
    IF v_run IS NULL THEN
      RAISE_APPLICATION_ERROR(-20004, 'There is no successful load yet.');
    END IF;

    title('Rejected readings of load run ' || v_run);
    FOR g IN (SELECT reason_code, COUNT(*) AS n
                FROM load_rejects
               WHERE run_id = v_run
               GROUP BY reason_code
               ORDER BY n DESC) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(g.reason_code, 18, '.') || ' ' || TO_CHAR(g.n, 'FM999,999,990') || ' rows. Examples:');
      FOR x IN (SELECT file_row, raw_device, raw_datetime, raw_pm25, raw_speed, raw_tile_id
                  FROM load_rejects
                 WHERE run_id = v_run AND reason_code = g.reason_code
                 ORDER BY file_row
                 FETCH FIRST 3 ROWS ONLY) LOOP
        DBMS_OUTPUT.PUT_LINE('    file row ' || RPAD(x.file_row, 9) || ' ' || x.raw_datetime ||
                             '  pm25=' || NVL(x.raw_pm25, 'empty') || '  speed=' || NVL(x.raw_speed, 'empty') ||
                             '  tile=' || NVL(x.raw_tile_id, 'empty'));
      END LOOP;
    END LOOP;
  END rejects_report;


  PROCEDURE sensors (p_user_id IN NUMBER) IS
  BEGIN
    pkg_security.check_access(p_user_id, 'VIEW_SENSORS');
    title('Sensors');
    DBMS_OUTPUT.PUT_LINE(RPAD('ID', 5) || RPAD('DEVICE', 32) || RPAD('STATUS', 9) || 'READINGS');
    FOR r IN (SELECT s.sensor_id, s.device_code, s.status, COUNT(r.reading_id) AS n
                FROM sensors s
                LEFT JOIN air_readings r ON r.sensor_id = s.sensor_id
               GROUP BY s.sensor_id, s.device_code, s.status
               ORDER BY s.sensor_id) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.sensor_id, 5) || RPAD(r.device_code, 32) || RPAD(r.status, 9) || TO_CHAR(r.n, 'FM999,999,990'));
    END LOOP;
  END sensors;


  PROCEDURE flag_sensor (p_user_id IN NUMBER, p_sensor_id IN NUMBER, p_status IN VARCHAR2) IS
  BEGIN
    pkg_admin.set_sensor_status(p_user_id, p_sensor_id, p_status);
  END flag_sensor;


  PROCEDURE list_users (p_user_id IN NUMBER) IS
  BEGIN
    pkg_security.check_access(p_user_id, 'LIST_USERS');
    title('Users');
    DBMS_OUTPUT.PUT_LINE(RPAD('ID', 5) || RPAD('USERNAME', 20) || RPAD('NAME', 24) || RPAD('ROLE', 20) || 'STATUS');
    FOR r IN (SELECT u.user_id, u.username, u.full_name, ro.role_name, u.status
                FROM app_users u JOIN roles ro ON ro.role_id = u.role_id
               ORDER BY u.user_id) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.user_id, 5) || RPAD(r.username, 20) || RPAD(r.full_name, 24) || RPAD(r.role_name, 20) || r.status);
    END LOOP;
  END list_users;


  PROCEDURE create_user (p_admin_id IN NUMBER, p_username IN VARCHAR2, p_full_name IN VARCHAR2, p_role_name IN VARCHAR2) IS
    v_role  roles.role_id%TYPE;
    v_id    app_users.user_id%TYPE;
  BEGIN
    pkg_security.check_access(p_admin_id, 'CREATE_USER');

    IF TRIM(p_username) IS NULL OR TRIM(p_full_name) IS NULL THEN
      RAISE_APPLICATION_ERROR(-20004, 'The username and the full name cannot be empty.');
    END IF;
    BEGIN
      SELECT role_id INTO v_role FROM roles WHERE role_name = UPPER(TRIM(p_role_name));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20004, 'Role ''' || p_role_name || ''' does not exist. Roles: ADMIN, ENV_OFFICER, SENSOR_TECHNICIAN, CITIZEN.');
    END;

    BEGIN
      INSERT INTO app_users (username, full_name, role_id)
      VALUES (LOWER(TRIM(p_username)), TRIM(p_full_name), v_role)
      RETURNING user_id INTO v_id;
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN
        RAISE_APPLICATION_ERROR(-20004, 'The username ''' || p_username || ''' already exists.');
    END;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('User ''' || LOWER(TRIM(p_username)) || ''' created with number ' || v_id || ' and role ' || UPPER(TRIM(p_role_name)) || '.');
  END create_user;


  PROCEDURE change_role (p_admin_id IN NUMBER, p_user_id IN NUMBER, p_role_name IN VARCHAR2) IS
    v_role  roles.role_id%TYPE;
  BEGIN
    pkg_security.check_access(p_admin_id, 'CHANGE_ROLE');
    IF p_admin_id = p_user_id THEN
      RAISE_APPLICATION_ERROR(-20004, 'You cannot change your own role.');
    END IF;
    BEGIN
      SELECT role_id INTO v_role FROM roles WHERE role_name = UPPER(TRIM(p_role_name));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20004, 'Role ''' || p_role_name || ''' does not exist. Roles: ADMIN, ENV_OFFICER, SENSOR_TECHNICIAN, CITIZEN.');
    END;
    UPDATE app_users SET role_id = v_role WHERE user_id = p_user_id;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20004, 'User ' || p_user_id || ' does not exist.');
    END IF;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('User ' || p_user_id || ' now has the role ' || UPPER(TRIM(p_role_name)) || '.');
  END change_role;


  PROCEDURE set_user_status (p_admin_id IN NUMBER, p_user_id IN NUMBER, p_status IN VARCHAR2) IS
  BEGIN
    pkg_admin.set_user_status(p_admin_id, p_user_id, p_status);
  END set_user_status;

END pkg_app;
/


