-- =============================================================
-- Final Project | Phase 13b : quake_ui_pkg (body)
-- Author : Keza Edwina | ID: 28073
-- =============================================================
-- Project : Global Earthquake Monitoring and Alert System
-- Run as  : quake_owner (connection QUAKE_DB), service XEPDB1
-- Purpose : interface Option B, one procedure per user action
-- Needs   : 14a, security_pkg, rules_pkg, prediction_pkg
-- =============================================================

SET SERVEROUTPUT ON

CREATE OR REPLACE PACKAGE BODY quake_ui_pkg AS

  PROCEDURE title(p_text IN VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('=== ' || p_text || ' ===');
  END title;

  PROCEDURE show_menu(p_user IN VARCHAR2) IS
    v_role VARCHAR2(30);
  BEGIN
    security_pkg.check_access(p_user, 'VIEW_REPORTS');
    v_role := security_pkg.get_role(p_user);
    title('Menu for ' || p_user || ' (' || v_role || ')');
    DBMS_OUTPUT.PUT_LINE('All roles : top_regions, events_per_decade, view_alerts, next_month_risk');
    IF v_role = 'SEISMOLOGIST' THEN
      DBMS_OUTPUT.PUT_LINE('Seismologist : add_event, run_prediction');
    ELSIF v_role = 'EMERGENCY_OFFICER' THEN
      DBMS_OUTPUT.PUT_LINE('Officer : acknowledge_alert, close_alert');
    ELSIF v_role = 'ADMIN' THEN
      DBMS_OUTPUT.PUT_LINE('Admin : set_threshold, deactivate_user, view_audit_log, run_prediction');
    END IF;
  END show_menu;

  PROCEDURE view_alerts(p_user IN VARCHAR2, p_status IN VARCHAR2) IS
    v_count NUMBER := 0;
  BEGIN
    security_pkg.check_access(p_user, 'VIEW_ALERTS');
    title(UPPER(p_status) || ' alerts');
    DBMS_OUTPUT.PUT_LINE(RPAD('ALERT', 7) || RPAD('EVENT', 14) || RPAD('LEVEL', 10)
                         || RPAD('MAG', 6) || RPAD('STATUS', 14) || 'CREATED');
    FOR rec IN (SELECT a.alert_id, e.usgs_id, l.level_name, e.magnitude, a.status,
                       TO_CHAR(a.created_at, 'YYYY-MM-DD HH24:MI') AS created
                FROM   alerts a
                JOIN   earthquake_events e ON e.event_id = a.event_id
                JOIN   alert_levels l ON l.level_id = a.level_id
                WHERE  a.status = UPPER(p_status)
                ORDER  BY a.created_at DESC
                FETCH FIRST 20 ROWS ONLY) LOOP
      v_count := v_count + 1;
      DBMS_OUTPUT.PUT_LINE(RPAD(rec.alert_id, 7) || RPAD(rec.usgs_id, 14)
                           || RPAD(rec.level_name, 10) || RPAD(rec.magnitude, 6)
                           || RPAD(rec.status, 14) || rec.created);
    END LOOP;
    IF v_count = 0 THEN
      DBMS_OUTPUT.PUT_LINE('No ' || UPPER(p_status) || ' alerts.');
    END IF;
  END view_alerts;

  PROCEDURE acknowledge_alert(p_user IN VARCHAR2, p_alert_id IN NUMBER,
                              p_note IN VARCHAR2) IS
  BEGIN
    rules_pkg.acknowledge_alert(p_user, p_alert_id, p_note);
  END acknowledge_alert;

  PROCEDURE close_alert(p_user IN VARCHAR2, p_alert_id IN NUMBER) IS
  BEGIN
    rules_pkg.close_alert(p_user, p_alert_id);
  END close_alert;

  PROCEDURE add_event(p_user IN VARCHAR2, p_usgs_id IN VARCHAR2, p_date IN DATE,
                      p_lat IN NUMBER, p_lon IN NUMBER, p_depth IN NUMBER,
                      p_magnitude IN NUMBER, p_mag_type IN VARCHAR2,
                      p_location IN VARCHAR2) IS
  BEGIN
    rules_pkg.add_event(p_user, p_usgs_id, p_date, p_lat, p_lon, p_depth,
                        p_magnitude, p_mag_type, p_location);
  END add_event;

  PROCEDURE top_regions(p_user IN VARCHAR2, p_n IN NUMBER) IS
  BEGIN
    security_pkg.check_access(p_user, 'VIEW_REPORTS');
    title('Top ' || p_n || ' regions by number of earthquakes');
    DBMS_OUTPUT.PUT_LINE(RPAD('REGION', 36) || LPAD('EVENTS', 8)
                         || LPAD('AVG MAG', 9) || LPAD('MAX MAG', 9));
    FOR rec IN (SELECT region_name, total_events, avg_magnitude, max_magnitude
                FROM   v_q1_top_regions
                ORDER  BY total_events DESC
                FETCH FIRST p_n ROWS ONLY) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(rec.region_name, 36) || LPAD(rec.total_events, 8)
                           || LPAD(rec.avg_magnitude, 9) || LPAD(rec.max_magnitude, 9));
    END LOOP;
  END top_regions;

  PROCEDURE events_per_decade(p_user IN VARCHAR2) IS
  BEGIN
    security_pkg.check_access(p_user, 'VIEW_REPORTS');
    title('Earthquakes per decade (1 star = about 1,000 events)');
    FOR rec IN (SELECT decade, total_events, avg_magnitude
                FROM   v_q2_events_per_decade
                ORDER  BY decade) LOOP
      DBMS_OUTPUT.PUT_LINE(LPAD(rec.decade, 5) || LPAD(rec.total_events, 8)
                           || '  avg mag ' || RPAD(rec.avg_magnitude, 5) || ' '
                           || RPAD('*', GREATEST(1, ROUND(rec.total_events / 1000)), '*'));
    END LOOP;
  END events_per_decade;

  PROCEDURE run_prediction(p_user IN VARCHAR2, p_year IN NUMBER, p_month IN NUMBER) IS
  BEGIN
    title('Prediction warnings for ' || p_year || '-' || LPAD(p_month, 2, '0'));
    prediction_pkg.generate_warnings(p_user, p_year, p_month);
  END run_prediction;

  PROCEDURE next_month_risk(p_user IN VARCHAR2, p_year IN NUMBER, p_month IN NUMBER) IS
  BEGIN
    prediction_pkg.show_warnings(p_user, p_year, p_month);
  END next_month_risk;

  PROCEDURE set_threshold(p_user IN VARCHAR2, p_level IN VARCHAR2,
                          p_min IN NUMBER, p_max IN NUMBER) IS
  BEGIN
    rules_pkg.set_threshold(p_user, p_level, p_min, p_max);
  END set_threshold;

  PROCEDURE deactivate_user(p_admin IN VARCHAR2, p_target IN VARCHAR2) IS
  BEGIN
    security_pkg.deactivate_user(p_admin, p_target);
    DBMS_OUTPUT.PUT_LINE('User ' || p_target || ' is now inactive.');
  END deactivate_user;

  PROCEDURE view_audit_log(p_user IN VARCHAR2, p_rows IN NUMBER) IS
  BEGIN
    security_pkg.check_access(p_user, 'VIEW_AUDIT');
    title('Last ' || p_rows || ' history records');
    DBMS_OUTPUT.PUT_LINE(RPAD('ID', 6) || RPAD('TABLE', 20) || RPAD('ACTION', 8)
                         || RPAD('RECORD', 14) || RPAD('BY', 15) || 'WHEN');
    FOR rec IN (SELECT audit_id, table_name, action, record_id, changed_by,
                       TO_CHAR(changed_at, 'YYYY-MM-DD HH24:MI') AS changed
                FROM   audit_log
                ORDER  BY audit_id DESC
                FETCH FIRST p_rows ROWS ONLY) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(rec.audit_id, 6) || RPAD(rec.table_name, 20)
                           || RPAD(rec.action, 8) || RPAD(NVL(rec.record_id, '-'), 14)
                           || RPAD(rec.changed_by, 15) || rec.changed);
    END LOOP;
  END view_audit_log;

END quake_ui_pkg;
/

SHOW ERRORS