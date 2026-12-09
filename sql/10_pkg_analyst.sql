-- =====================================================================
-- 10_pkg_analyst.sql  (run as RSAMS)
-- ROAD SAFETY ANALYST: answers the 6 proposal questions, finds high-risk
-- areas, manages alerts. Ref cursors feed the website/notebooks; the
-- PRINT_* procedures give the same answers as formatted DBMS_OUTPUT.
-- =====================================================================

CREATE OR REPLACE PACKAGE pkg_analyst AS
  c_roles CONSTANT VARCHAR2(40) := 'ANALYST,ADMIN';

  FUNCTION q1_top_areas      (p_level IN VARCHAR2 DEFAULT 'LA', p_top IN PLS_INTEGER DEFAULT 15) RETURN SYS_REFCURSOR;
  FUNCTION q2_by_month       RETURN SYS_REFCURSOR;
  FUNCTION q3_factors        (p_factor IN VARCHAR2 DEFAULT 'LIGHT') RETURN SYS_REFCURSOR;
  FUNCTION q4_vehicle_types  RETURN SYS_REFCURSOR;
  FUNCTION q5_casualty_severity RETURN SYS_REFCURSOR;
  FUNCTION q6_weather_surface RETURN SYS_REFCURSOR;
  FUNCTION time_heatmap      RETURN SYS_REFCURSOR;

  -- risk score = fatal*10 + serious*3 + slight*1, per 100 collisions shown too
  FUNCTION high_risk_areas   (p_top IN PLS_INTEGER DEFAULT 15, p_min_collisions IN PLS_INTEGER DEFAULT 100) RETURN SYS_REFCURSOR;
  FUNCTION risk_score        (p_fatal IN NUMBER, p_serious IN NUMBER, p_slight IN NUMBER) RETURN NUMBER DETERMINISTIC;
  FUNCTION kpis              RETURN SYS_REFCURSOR;

  FUNCTION  get_alerts       (p_status IN VARCHAR2 DEFAULT 'OPEN') RETURN SYS_REFCURSOR;
  PROCEDURE acknowledge_alert (p_alert_id IN NUMBER);

  PROCEDURE print_question   (p_question IN PLS_INTEGER);
  PROCEDURE print_high_risk_areas (p_top IN PLS_INTEGER DEFAULT 10);
END pkg_analyst;
/

CREATE OR REPLACE PACKAGE BODY pkg_analyst AS

  FUNCTION risk_score (p_fatal IN NUMBER, p_serious IN NUMBER, p_slight IN NUMBER) RETURN NUMBER DETERMINISTIC IS
  BEGIN
    RETURN NVL(p_fatal, 0) * 10 + NVL(p_serious, 0) * 3 + NVL(p_slight, 0);
  END risk_score;

  FUNCTION q1_top_areas (p_level IN VARCHAR2 DEFAULT 'LA', p_top IN PLS_INTEGER DEFAULT 15) RETURN SYS_REFCURSOR IS
    l_rc SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role(c_roles);
    IF UPPER(p_level) = 'FORCE' THEN
      OPEN l_rc FOR
        SELECT police_force AS area, COUNT(*) AS collisions,
               SUM(CASE WHEN severity_code = 1 THEN 1 ELSE 0 END) AS fatal,
               SUM(CASE WHEN severity_code = 2 THEN 1 ELSE 0 END) AS serious,
               SUM(number_of_casualties) AS casualties
          FROM v_collision_facts GROUP BY police_force
         ORDER BY collisions DESC FETCH FIRST p_top ROWS ONLY;
    ELSE
      OPEN l_rc FOR
        SELECT local_authority AS area, MIN(police_force) AS police_force, COUNT(*) AS collisions,
               SUM(CASE WHEN severity_code = 1 THEN 1 ELSE 0 END) AS fatal,
               SUM(CASE WHEN severity_code = 2 THEN 1 ELSE 0 END) AS serious,
               SUM(number_of_casualties) AS casualties
          FROM v_collision_facts GROUP BY local_authority
         ORDER BY collisions DESC FETCH FIRST p_top ROWS ONLY;
    END IF;
    RETURN l_rc;
  END q1_top_areas;

  FUNCTION q2_by_month RETURN SYS_REFCURSOR IS
    l_rc SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role(c_roles);
    OPEN l_rc FOR
      SELECT collision_month AS month_number, month_name, COUNT(*) AS collisions,
             SUM(CASE WHEN severity_code = 1 THEN 1 ELSE 0 END) AS fatal,
             SUM(CASE WHEN severity_code = 2 THEN 1 ELSE 0 END) AS serious,
             ROUND(COUNT(*) / EXTRACT(DAY FROM LAST_DAY(MIN(collision_date))), 1) AS per_day
        FROM v_collision_facts GROUP BY collision_month, month_name ORDER BY collision_month;
    RETURN l_rc;
  END q2_by_month;

  FUNCTION q3_factors (p_factor IN VARCHAR2 DEFAULT 'LIGHT') RETURN SYS_REFCURSOR IS
    l_rc  SYS_REFCURSOR;
    l_col VARCHAR2(30);
  BEGIN
    pkg_security.require_role(c_roles);
    -- whitelist -> safe dynamic SQL (no user text is concatenated)
    l_col := CASE UPPER(p_factor)
               WHEN 'LIGHT'      THEN 'light_condition'
               WHEN 'SPEED'      THEN 'TO_CHAR(speed_limit) || '' mph'''
               WHEN 'ROAD_TYPE'  THEN 'road_type'
               WHEN 'JUNCTION'   THEN 'junction_detail'
               WHEN 'HAZARD'     THEN 'carriageway_hazard'
               WHEN 'SPECIAL'    THEN 'special_conditions'
               WHEN 'URBAN'      THEN 'urban_rural'
               WHEN 'DAY'        THEN 'day_name'
             END;
    IF UPPER(p_factor) = 'MANOEUVRE' THEN
      OPEN l_rc FOR
        SELECT manoeuvre AS factor, SUM(vehicles_involved) AS collisions,
               SUM(CASE WHEN collision_severity = 'Fatal' THEN vehicles_involved ELSE 0 END) AS fatal,
               ROUND(100 * SUM(CASE WHEN collision_severity = 'Fatal' THEN vehicles_involved ELSE 0 END)
                     / SUM(vehicles_involved), 2) AS fatal_pct
          FROM v_ai_vehicle_involvement GROUP BY manoeuvre ORDER BY collisions DESC;
      RETURN l_rc;
    ELSIF l_col IS NULL THEN
      pkg_err.raise_error(pkg_err.c_invalid_value,
        'Unknown factor "' || p_factor || '". Use LIGHT, SPEED, ROAD_TYPE, JUNCTION, HAZARD, SPECIAL, URBAN, DAY or MANOEUVRE.');
    END IF;
    OPEN l_rc FOR
      'SELECT ' || l_col || ' AS factor, COUNT(*) AS collisions,
              SUM(CASE WHEN severity_code = 1 THEN 1 ELSE 0 END) AS fatal,
              ROUND(100 * SUM(CASE WHEN severity_code = 1 THEN 1 ELSE 0 END) / COUNT(*), 2) AS fatal_pct,
              ROUND(100 * SUM(CASE WHEN severity_code <= 2 THEN 1 ELSE 0 END) / COUNT(*), 2) AS ksi_pct
         FROM v_collision_facts GROUP BY ' || l_col || ' ORDER BY collisions DESC';
    RETURN l_rc;
  END q3_factors;

  FUNCTION q4_vehicle_types RETURN SYS_REFCURSOR IS
    l_rc SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role(c_roles);
    OPEN l_rc FOR
      SELECT vehicle_type, vehicle_group, SUM(vehicles_involved) AS vehicles,
             SUM(CASE WHEN collision_severity = 'Fatal' THEN vehicles_involved ELSE 0 END) AS in_fatal_collisions,
             ROUND(100 * SUM(vehicles_involved) / SUM(SUM(vehicles_involved)) OVER (), 2) AS share_pct
        FROM v_ai_vehicle_involvement GROUP BY vehicle_type, vehicle_group ORDER BY vehicles DESC;
    RETURN l_rc;
  END q4_vehicle_types;

  FUNCTION q5_casualty_severity RETURN SYS_REFCURSOR IS
    l_rc SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role(c_roles);
    OPEN l_rc FOR
      SELECT casualty_severity, casualty_class, SUM(casualties) AS casualties
        FROM v_ai_casualty_summary GROUP BY casualty_severity, casualty_class
       ORDER BY DECODE(casualty_severity, 'Fatal', 1, 'Serious', 2, 3), casualties DESC;
    RETURN l_rc;
  END q5_casualty_severity;

  FUNCTION q6_weather_surface RETURN SYS_REFCURSOR IS
    l_rc SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role(c_roles);
    OPEN l_rc FOR
      SELECT weather, road_surface, SUM(collisions) AS collisions, SUM(fatal_collisions) AS fatal,
             ROUND(100 * SUM(fatal_collisions + serious_collisions) / SUM(collisions), 2) AS ksi_pct
        FROM v_ai_conditions GROUP BY weather, road_surface ORDER BY collisions DESC;
    RETURN l_rc;
  END q6_weather_surface;

  FUNCTION time_heatmap RETURN SYS_REFCURSOR IS
    l_rc SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role(c_roles);
    OPEN l_rc FOR
      SELECT day_number, day_name, hour_of_day, collisions FROM v_ai_time_patterns
       WHERE hour_of_day IS NOT NULL ORDER BY day_number, hour_of_day;
    RETURN l_rc;
  END time_heatmap;

  FUNCTION high_risk_areas (p_top IN PLS_INTEGER DEFAULT 15, p_min_collisions IN PLS_INTEGER DEFAULT 100) RETURN SYS_REFCURSOR IS
    l_rc SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role(c_roles);
    OPEN l_rc FOR
      SELECT local_authority, police_force, collisions, fatal, serious,
             pkg_analyst.risk_score(fatal, serious, slight) AS risk_score,
             ROUND(100 * pkg_analyst.risk_score(fatal, serious, slight) / collisions, 1) AS risk_per_100,
             ROUND(100 * (fatal + serious) / collisions, 1) AS ksi_pct
        FROM (SELECT local_authority, MIN(police_force) AS police_force, COUNT(*) AS collisions,
                     SUM(CASE WHEN severity_code = 1 THEN 1 ELSE 0 END) AS fatal,
                     SUM(CASE WHEN severity_code = 2 THEN 1 ELSE 0 END) AS serious,
                     SUM(CASE WHEN severity_code = 3 THEN 1 ELSE 0 END) AS slight
                FROM v_collision_facts GROUP BY local_authority)
       WHERE collisions >= p_min_collisions
       ORDER BY risk_per_100 DESC FETCH FIRST p_top ROWS ONLY;
    RETURN l_rc;
  END high_risk_areas;

  FUNCTION kpis RETURN SYS_REFCURSOR IS
    l_rc SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role('ANALYST,ADMIN,DATA_OFFICER');
    OPEN l_rc FOR
      SELECT (SELECT COUNT(*) FROM collisions) AS collisions,
             (SELECT COUNT(*) FROM vehicles)   AS vehicles,
             (SELECT COUNT(*) FROM casualties) AS casualties,
             (SELECT COUNT(*) FROM casualties WHERE severity_code = 1) AS killed,
             (SELECT COUNT(*) FROM casualties WHERE severity_code = 2) AS seriously_injured,
             (SELECT COUNT(*) FROM collisions WHERE is_verified = 'N') AS unverified,
             (SELECT COUNT(*) FROM risk_alerts WHERE status = 'OPEN') AS open_alerts,
             (SELECT COUNT(*) FROM etl_rejects WHERE action_taken = 'REJECTED') AS rejected_rows
        FROM dual;
    RETURN l_rc;
  END kpis;

  FUNCTION get_alerts (p_status IN VARCHAR2 DEFAULT 'OPEN') RETURN SYS_REFCURSOR IS
    l_rc SYS_REFCURSOR;
  BEGIN
    pkg_security.require_role('ANALYST,ADMIN,DATA_OFFICER');
    OPEN l_rc FOR
      SELECT a.alert_id, a.alert_type, a.alert_level, f.force_name AS police_force, a.reference_key,
             a.message, a.status, a.created_at, a.acknowledged_by, a.acknowledged_at
        FROM risk_alerts a LEFT JOIN police_forces f ON f.police_force_code = a.police_force_code
       WHERE p_status IS NULL OR a.status = UPPER(p_status)
       ORDER BY a.alert_id DESC;
    RETURN l_rc;
  END get_alerts;

  PROCEDURE acknowledge_alert (p_alert_id IN NUMBER) IS
    l_status risk_alerts.status%TYPE;
  BEGIN
    pkg_security.require_role(c_roles);
    BEGIN
      SELECT status INTO l_status FROM risk_alerts WHERE alert_id = p_alert_id FOR UPDATE;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      pkg_err.raise_error(pkg_err.c_not_found, 'Alert ' || p_alert_id || ' not found.');
    END;
    IF l_status = 'ACKNOWLEDGED' THEN
      pkg_err.raise_error(pkg_err.c_invalid_value, 'Alert ' || p_alert_id || ' is already acknowledged.');
    END IF;
    UPDATE risk_alerts
       SET status = 'ACKNOWLEDGED', acknowledged_by = pkg_security.current_username, acknowledged_at = SYSTIMESTAMP
     WHERE alert_id = p_alert_id;
    pkg_security.audit_event('ACK_ALERT', 'RISK_ALERTS', TO_CHAR(p_alert_id), 'status=OPEN', 'status=ACKNOWLEDGED');
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('OK: alert ' || p_alert_id || ' acknowledged.');
  END acknowledge_alert;

  -- ------------------------------------------------------------------
  -- formatted DBMS_OUTPUT versions (Option B style, used in the demo)
  -- ------------------------------------------------------------------
  PROCEDURE print_cursor_2col (p_title VARCHAR2, p_rc IN OUT SYS_REFCURSOR, p_cols PLS_INTEGER) IS
    l_c NUMBER; l_cnt PLS_INTEGER; l_desc DBMS_SQL.DESC_TAB; l_val VARCHAR2(4000); l_line VARCHAR2(4000);
  BEGIN
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== ' || p_title || ' ===');
    l_c := DBMS_SQL.TO_CURSOR_NUMBER(p_rc);
    DBMS_SQL.DESCRIBE_COLUMNS(l_c, l_cnt, l_desc);
    l_line := NULL;
    FOR i IN 1 .. LEAST(l_cnt, p_cols) LOOP
      DBMS_SQL.DEFINE_COLUMN(l_c, i, l_val, 4000);
      l_line := l_line || CASE WHEN i = 1 THEN RPAD(l_desc(i).col_name, 40) ELSE LPAD(l_desc(i).col_name, 14) END;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE(l_line);
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 40 + 14 * (LEAST(l_cnt, p_cols) - 1), '-'));
    WHILE DBMS_SQL.FETCH_ROWS(l_c) > 0 LOOP
      l_line := NULL;
      FOR i IN 1 .. LEAST(l_cnt, p_cols) LOOP
        DBMS_SQL.COLUMN_VALUE(l_c, i, l_val);
        l_line := l_line || CASE WHEN i = 1 THEN RPAD(SUBSTR(NVL(l_val, '-'), 1, 39), 40) ELSE LPAD(NVL(l_val, '-'), 14) END;
      END LOOP;
      DBMS_OUTPUT.PUT_LINE(l_line);
    END LOOP;
    DBMS_SQL.CLOSE_CURSOR(l_c);
  END print_cursor_2col;

  PROCEDURE print_question (p_question IN PLS_INTEGER) IS
    l_rc SYS_REFCURSOR;
  BEGIN
    CASE p_question
      WHEN 1 THEN l_rc := q1_top_areas('LA', 15);     print_cursor_2col('Q1 Areas with the most collisions', l_rc, 6);
      WHEN 2 THEN l_rc := q2_by_month;                print_cursor_2col('Q2 Collisions by month', l_rc, 6);
      WHEN 3 THEN l_rc := q3_factors('LIGHT');        print_cursor_2col('Q3 Factors: light conditions', l_rc, 5);
                  l_rc := q3_factors('SPEED');        print_cursor_2col('Q3 Factors: speed limit', l_rc, 5);
                  l_rc := q3_factors('MANOEUVRE');    print_cursor_2col('Q3 Factors: vehicle manoeuvre', l_rc, 4);
      WHEN 4 THEN l_rc := q4_vehicle_types;           print_cursor_2col('Q4 Vehicle types involved', l_rc, 5);
      WHEN 5 THEN l_rc := q5_casualty_severity;       print_cursor_2col('Q5 Casualties by severity', l_rc, 3);
      WHEN 6 THEN l_rc := q6_weather_surface;         print_cursor_2col('Q6 Weather and road surface', l_rc, 5);
      ELSE pkg_err.raise_error(pkg_err.c_invalid_value, 'Question must be 1 to 6.');
    END CASE;
  END print_question;

  PROCEDURE print_high_risk_areas (p_top IN PLS_INTEGER DEFAULT 10) IS
    l_rc SYS_REFCURSOR;
  BEGIN
    l_rc := high_risk_areas(p_top, 100);
    print_cursor_2col('High-risk local authorities (risk score per 100 collisions)', l_rc, 8);
  END print_high_risk_areas;
END pkg_analyst;
/
