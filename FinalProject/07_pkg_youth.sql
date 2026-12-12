/*
  Project : Youth Jobs Tracker
  Student : Keza Uluat Kendra (29083)
  Course  : INSY 8311 Database Development with PL/SQL
  File    : 07_pkg_youth.sql
  Purpose : Option B - one procedure for each user action, run in SQL Developer,
            results printed with DBMS_OUTPUT. Every action checks the user's
            role and account status first (pkg_access.check_access).
  Run as  : youth_jobs

  Custom error codes used here:
    ORA-20011  an officer can only manage programs in their own district (rule 4)
    ORA-20013  number of places must be greater than 0
    ORA-20014  program not found or already closed
    ORA-20015  program is not open for enrollment
    ORA-20016  a job seeker can only join programs in their own district
    ORA-20017  job seeker is already enrolled in this program
    ORA-20018  status must be ACTIVE or INACTIVE

  Menu support:
    reload_data  only a user with LOAD_DATA (the admin) can reload the survey data
    get_user_id  turns a username into the user id used by every procedure
    login        checks the username and status, then shows the role and allowed actions
*/

SET SERVEROUTPUT ON

CREATE OR REPLACE PACKAGE pkg_youth AS
  PROCEDURE create_program (p_user_id NUMBER, p_district VARCHAR2, p_name VARCHAR2,
                            p_places NUMBER, p_start_date DATE DEFAULT TRUNC(SYSDATE) + 30);
  PROCEDURE close_program (p_user_id NUMBER, p_program_id NUMBER);
  PROCEDURE enroll (p_user_id NUMBER, p_program_id NUMBER);
  PROCEDURE show_programs (p_user_id NUMBER);
  PROCEDURE show_my_district (p_user_id NUMBER);
  PROCEDURE show_district_report (p_user_id NUMBER);
  PROCEDURE set_user_status (p_admin_id NUMBER, p_username VARCHAR2, p_status VARCHAR2);
  PROCEDURE reload_data (p_user_id NUMBER);
  FUNCTION  get_user_id (p_username VARCHAR2) RETURN NUMBER;
  PROCEDURE login (p_username VARCHAR2);
END pkg_youth;
/

CREATE OR REPLACE PACKAGE BODY pkg_youth AS

  PROCEDURE create_program (p_user_id NUMBER, p_district VARCHAR2, p_name VARCHAR2,
                            p_places NUMBER, p_start_date DATE DEFAULT TRUNC(SYSDATE) + 30) IS
    v_district_id NUMBER;
    v_program_id  NUMBER;
  BEGIN
    pkg_access.check_access(p_user_id, 'CREATE_PROGRAM');

    v_district_id := pkg_stats.get_district_id(p_district);

    IF v_district_id <> NVL(pkg_access.get_user_district(p_user_id), -1) THEN
      RAISE_APPLICATION_ERROR(-20011, 'You can only create programs in your own district (rule 4).');
    END IF;

    IF p_places IS NULL OR p_places <= 0 THEN
      RAISE_APPLICATION_ERROR(-20013, 'Number of places must be greater than 0.');
    END IF;

    INSERT INTO training_programs (program_name, district_id, created_by, total_places, start_date)
    VALUES (p_name, v_district_id, p_user_id, p_places, p_start_date)
    RETURNING program_id INTO v_program_id;

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Program "' || p_name || '" created in ' || INITCAP(p_district)
      || ' (id ' || v_program_id || ', ' || p_places || ' places). Status: OPEN.');
  END create_program;

  PROCEDURE close_program (p_user_id NUMBER, p_program_id NUMBER) IS
    v_district_id NUMBER;
    v_status      VARCHAR2(10);
    v_name        VARCHAR2(100);
  BEGIN
    pkg_access.check_access(p_user_id, 'CLOSE_PROGRAM');

    BEGIN
      SELECT district_id, status, program_name
      INTO v_district_id, v_status, v_name
      FROM training_programs
      WHERE program_id = p_program_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20014, 'Program ' || p_program_id || ' does not exist.');
    END;

    IF v_district_id <> NVL(pkg_access.get_user_district(p_user_id), -1) THEN
      RAISE_APPLICATION_ERROR(-20011, 'You can only close programs in your own district (rule 4).');
    END IF;

    IF v_status = 'CLOSED' THEN
      RAISE_APPLICATION_ERROR(-20014, 'Program "' || v_name || '" is already closed.');
    END IF;

    UPDATE training_programs SET status = 'CLOSED' WHERE program_id = p_program_id;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Program "' || v_name || '" is now CLOSED.');
  END close_program;

  PROCEDURE enroll (p_user_id NUMBER, p_program_id NUMBER) IS
    v_district_id NUMBER;
    v_status      VARCHAR2(10);
    v_name        VARCHAR2(100);
    v_count       NUMBER;
    v_filled      NUMBER;
    v_total       NUMBER;
  BEGIN
    pkg_access.check_access(p_user_id, 'ENROLL_PROGRAM');

    BEGIN
      SELECT district_id, status, program_name
      INTO v_district_id, v_status, v_name
      FROM training_programs
      WHERE program_id = p_program_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20014, 'Program ' || p_program_id || ' does not exist.');
    END;

    IF v_status <> 'OPEN' THEN
      RAISE_APPLICATION_ERROR(-20015, 'Program "' || v_name || '" is ' || v_status || ', you cannot join it.');
    END IF;

    IF v_district_id <> NVL(pkg_access.get_user_district(p_user_id), -1) THEN
      RAISE_APPLICATION_ERROR(-20016, 'You can only join programs in your own district.');
    END IF;

    SELECT COUNT(*) INTO v_count
    FROM enrollments
    WHERE program_id = p_program_id AND user_id = p_user_id;

    IF v_count > 0 THEN
      RAISE_APPLICATION_ERROR(-20017, 'You are already enrolled in "' || v_name || '".');
    END IF;

    INSERT INTO enrollments (program_id, user_id) VALUES (p_program_id, p_user_id);
    COMMIT;

    SELECT filled_places, total_places, status INTO v_filled, v_total, v_status
    FROM training_programs WHERE program_id = p_program_id;

    DBMS_OUTPUT.PUT_LINE('Enrolled in "' || v_name || '". Places filled: ' || v_filled || '/' || v_total
      || '. Status: ' || v_status || '.');
  END enroll;

  PROCEDURE show_programs (p_user_id NUMBER) IS
    CURSOR c_programs IS
      SELECT t.program_id, t.program_name, d.district_name, t.filled_places, t.total_places, t.status
      FROM training_programs t
      JOIN districts d ON d.district_id = t.district_id
      ORDER BY t.program_id;
    v_row c_programs%ROWTYPE;
  BEGIN
    pkg_access.check_access(p_user_id, 'VIEW_PROGRAMS');

    DBMS_OUTPUT.PUT_LINE(RPAD('ID', 5) || RPAD('PROGRAM', 30) || RPAD('DISTRICT', 14) || RPAD('PLACES', 10) || 'STATUS');
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 66, '-'));
    OPEN c_programs;
    LOOP
      FETCH c_programs INTO v_row;
      EXIT WHEN c_programs%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(RPAD(v_row.program_id, 5) || RPAD(v_row.program_name, 30)
        || RPAD(v_row.district_name, 14) || RPAD(v_row.filled_places || '/' || v_row.total_places, 10) || v_row.status);
    END LOOP;
    IF c_programs%ROWCOUNT = 0 THEN
      DBMS_OUTPUT.PUT_LINE('No training programs yet.');
    END IF;
    CLOSE c_programs;
  END show_programs;

  PROCEDURE show_my_district (p_user_id NUMBER) IS
    v_district_id NUMBER;
    v_name        VARCHAR2(50);
    v_rate        NUMBER;
    v_found       BOOLEAN := FALSE;
  BEGIN
    pkg_access.check_access(p_user_id, 'VIEW_DISTRICT');

    v_district_id := pkg_access.get_user_district(p_user_id);
    SELECT district_name INTO v_name FROM districts WHERE district_id = v_district_id;
    v_rate := pkg_stats.get_youth_rate(v_district_id);

    DBMS_OUTPUT.PUT_LINE('District: ' || v_name);
    DBMS_OUTPUT.PUT_LINE('Youth unemployment (16-30): ' || v_rate || '%');
    DBMS_OUTPUT.PUT_LINE('Open training programs:');
    FOR p IN (SELECT program_id, program_name, total_places - filled_places AS free_places, start_date
              FROM training_programs
              WHERE district_id = v_district_id AND status = 'OPEN'
              ORDER BY start_date) LOOP
      v_found := TRUE;
      DBMS_OUTPUT.PUT_LINE('  [' || p.program_id || '] ' || p.program_name || ' - ' || p.free_places
        || ' places left, starts ' || TO_CHAR(p.start_date, 'DD-MON-YYYY'));
    END LOOP;
    IF NOT v_found THEN
      DBMS_OUTPUT.PUT_LINE('  None at the moment.');
    END IF;
  END show_my_district;

  PROCEDURE show_district_report (p_user_id NUMBER) IS
    TYPE t_names IS TABLE OF VARCHAR2(50);
    TYPE t_rates IS TABLE OF NUMBER;
    v_names    t_names;
    v_rates    t_rates;
    v_programs t_rates;
  BEGIN
    pkg_access.check_access(p_user_id, 'VIEW_REPORTS');

    SELECT s.district_name, s.youth_unemp_rate,
           (SELECT COUNT(*) FROM training_programs t
            WHERE t.district_id = s.district_id AND t.status IN ('OPEN', 'FULL'))
    BULK COLLECT INTO v_names, v_rates, v_programs
    FROM v_district_youth_stats s
    ORDER BY s.youth_unemp_rate DESC;

    DBMS_OUTPUT.PUT_LINE('Youth unemployment by district (16-30, LFS 2023)');
    DBMS_OUTPUT.PUT_LINE(RPAD('RANK', 6) || RPAD('DISTRICT', 14) || RPAD('RATE %', 9) || 'ACTIVE PROGRAMS');
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 45, '-'));
    FOR i IN 1 .. v_names.COUNT LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(i, 6) || RPAD(v_names(i), 14) || RPAD(v_rates(i), 9) || v_programs(i));
    END LOOP;
  END show_district_report;

  PROCEDURE set_user_status (p_admin_id NUMBER, p_username VARCHAR2, p_status VARCHAR2) IS
  BEGIN
    pkg_access.check_access(p_admin_id, 'MANAGE_USERS');

    IF UPPER(p_status) NOT IN ('ACTIVE', 'INACTIVE') THEN
      RAISE_APPLICATION_ERROR(-20018, 'Status must be ACTIVE or INACTIVE.');
    END IF;

    UPDATE app_users SET status = UPPER(p_status) WHERE username = p_username;

    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20003, 'User ' || p_username || ' does not exist.');
    END IF;

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('User ' || p_username || ' is now ' || UPPER(p_status) || '.');
  END set_user_status;

  PROCEDURE reload_data (p_user_id NUMBER) IS
  BEGIN
    pkg_access.check_access(p_user_id, 'LOAD_DATA');
    pkg_load.run_load;
  END reload_data;

  FUNCTION get_user_id (p_username VARCHAR2) RETURN NUMBER IS
    v_user_id NUMBER;
  BEGIN
    SELECT user_id INTO v_user_id
    FROM app_users
    WHERE username = LOWER(TRIM(p_username));

    RETURN v_user_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20003, 'User ' || p_username || ' does not exist.');
  END get_user_id;

  PROCEDURE login (p_username VARCHAR2) IS
    v_user_id   NUMBER;
    v_full_name app_users.full_name%TYPE;
    v_status    app_users.status%TYPE;
    v_role_id   app_users.role_id%TYPE;
    v_role      roles.role_name%TYPE;
    v_district  VARCHAR2(50);

    CURSOR c_actions IS
      SELECT action_name
      FROM role_permissions
      WHERE role_id = v_role_id
      ORDER BY action_name;
  BEGIN
    v_user_id := get_user_id(p_username);

    SELECT u.full_name, u.status, u.role_id, r.role_name, NVL(d.district_name, 'All districts')
    INTO v_full_name, v_status, v_role_id, v_role, v_district
    FROM app_users u
    JOIN roles r ON r.role_id = u.role_id
    LEFT JOIN districts d ON d.district_id = u.district_id
    WHERE u.user_id = v_user_id;

    IF v_status = 'INACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20001, 'Account ' || p_username || ' is inactive. Contact the admin.');
    END IF;

    DBMS_OUTPUT.PUT_LINE('Welcome ' || v_full_name);
    DBMS_OUTPUT.PUT_LINE('Role     : ' || v_role);
    DBMS_OUTPUT.PUT_LINE('District : ' || v_district);
    DBMS_OUTPUT.PUT_LINE('You are allowed to:');

    FOR r IN c_actions LOOP
      DBMS_OUTPUT.PUT_LINE('  - ' || r.action_name);
    END LOOP;
  END login;

END pkg_youth;
/

SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_name, object_type;
