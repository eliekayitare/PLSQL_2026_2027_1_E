-- =====================================================================
-- 04_errors_rules_security.sql        
--   1) pkg_errors   our own named errors (custom exceptions)
--   2) pkg_rules    ALL the limits in ONE place (change a rule = change one number)
--   3) pkg_security the door: every action asks it first (role + active account)
-- =====================================================================

CREATE OR REPLACE PACKAGE pkg_errors AS
  e_inactive_user   EXCEPTION;  PRAGMA EXCEPTION_INIT(e_inactive_user,   -20001);
  e_not_authorised  EXCEPTION;  PRAGMA EXCEPTION_INIT(e_not_authorised,  -20002);
  e_unknown_user    EXCEPTION;  PRAGMA EXCEPTION_INIT(e_unknown_user,    -20003);
  e_invalid_input   EXCEPTION;  PRAGMA EXCEPTION_INIT(e_invalid_input,   -20004);
  e_duplicate_alert EXCEPTION;  PRAGMA EXCEPTION_INIT(e_duplicate_alert, -20005);
  e_bad_transition  EXCEPTION;  PRAGMA EXCEPTION_INIT(e_bad_transition,  -20006);
  e_counts_mismatch EXCEPTION;  PRAGMA EXCEPTION_INIT(e_counts_mismatch, -20010);
END pkg_errors;
/

CREATE OR REPLACE PACKAGE pkg_rules AS
  c_min_pm25    CONSTANT NUMBER := 0;    
  c_max_pm25   CONSTANT NUMBER := 500;   
  c_flag_pm25  CONSTANT NUMBER:= 250;    
  c_min_speed    CONSTANT NUMBER := 0;   
  c_max_speed    CONSTANT NUMBER  := 120;
  c_lat_min    CONSTANT NUMBER:= -2.17;  
  c_lat_max    CONSTANT NUMBER := -1.84;
  c_lon_min    CONSTANT NUMBER  := 29.89;
  c_lon_max     CONSTANT NUMBER := 30.26;
  c_tz_offset_hrs CONSTANT NUMBER:= 2;      
  c_batch_size    CONSTANT PLS_INTEGER  := 1000;
  c_min_readings_per_hour  CONSTANT NUMBER:= 5;
  c_alert_level   CONSTANT NUMBER := 4;      
  END pkg_rules;
/

CREATE OR REPLACE PACKAGE pkg_security AS
  -- the APPLICATION user who is acting right now (set by check_access, read by the history triggers)
  g_user_id  NUMBER;
  PROCEDURE check_access (p_user_id IN NUMBER, p_action IN VARCHAR2);
  -- TRUE if this user is active and his role allows the action (never raises an error; used by the help menu)
  FUNCTION can_do (p_user_id IN NUMBER, p_action IN VARCHAR2) RETURN BOOLEAN;
END pkg_security;
/

CREATE OR REPLACE PACKAGE BODY pkg_security AS

  -- which role may do which action (one place to read and to change)
  FUNCTION role_may (p_role IN VARCHAR2, p_action IN VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    IF p_action IN ('RUN_LOAD', 'VIEW_REJECTS', 'LOAD_REPORT', 'VIEW_SENSORS') THEN
      RETURN p_role IN ('ADMIN', 'SENSOR_TECHNICIAN');
    ELSIF p_action = 'FLAG_SENSOR' THEN
      RETURN p_role = 'SENSOR_TECHNICIAN';
    ELSIF p_action IN ('RESET_DATA', 'MANAGE_USERS', 'LIST_USERS', 'CREATE_USER', 'CHANGE_ROLE') THEN
      RETURN p_role = 'ADMIN';
    ELSIF p_action IN ('ACK_ALERT', 'CLOSE_ALERT', 'OPEN_ALERT', 'EDIT_THRESHOLD', 'BUILD_STATS', 'LIST_ALERTS') THEN
      RETURN p_role IN ('ENV_OFFICER', 'ADMIN');
    ELSIF p_action IN ('VIEW_AIR_QUALITY', 'SUBSCRIBE_ALERTS', 'MY_AREAS') THEN
      RETURN p_role IN ('ADMIN', 'ENV_OFFICER', 'SENSOR_TECHNICIAN', 'CITIZEN');
    ELSE
      RETURN FALSE;    
    END IF;
  END role_may;

  PROCEDURE check_access (p_user_id IN NUMBER, p_action IN VARCHAR2) IS
    v_status  app_users.status%TYPE;
    v_role    roles.role_name%TYPE;
  BEGIN
    BEGIN
      SELECT u.status, r.role_name
        INTO v_status, v_role
        FROM app_users u
        JOIN roles r ON r.role_id = u.role_id
       WHERE u.user_id = p_user_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20003, 'Unknown user. Access denied.');
    END;

    IF v_status <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20001, 'Your account is inactive. Contact the admin.');
    END IF;

    IF NOT role_may(v_role, p_action) THEN
      RAISE_APPLICATION_ERROR(-20002, 'Role ' || v_role || ' cannot ' || p_action || '.');
    END IF;

    g_user_id := p_user_id;     
  END check_access;

  FUNCTION can_do (p_user_id IN NUMBER, p_action IN VARCHAR2) RETURN BOOLEAN IS
    v_status  app_users.status%TYPE;
    v_role    roles.role_name%TYPE;
  BEGIN
    SELECT u.status, r.role_name
      INTO v_status, v_role
      FROM app_users u
      JOIN roles r ON r.role_id = u.role_id
     WHERE u.user_id = p_user_id;
    RETURN v_status = 'ACTIVE' AND role_may(v_role, p_action);
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN FALSE;
  END can_do;

END pkg_security;
/


