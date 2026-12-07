-- =============================================================
-- Final Project | Phase 7 : business_rules_pkg
-- Author : Keza Edwina | ID: 28073
-- =============================================================
-- Project : Global Earthquake Monitoring and Alert System
-- Run as  : quake_owner (connection QUAKE_DB), service XEPDB1
-- Purpose : user actions that enforce the business rules in PL/SQL
-- Needs   : 03 tables, 05a helpers, 06 security package
-- =============================================================

SET SERVEROUTPUT ON

CREATE OR REPLACE PACKAGE rules_pkg AS
  PROCEDURE add_event(p_user IN VARCHAR2, p_usgs_id IN VARCHAR2,
                      p_date IN DATE, p_lat IN NUMBER, p_lon IN NUMBER,
                      p_depth IN NUMBER, p_magnitude IN NUMBER,
                      p_mag_type IN VARCHAR2, p_location IN VARCHAR2);
  PROCEDURE acknowledge_alert(p_user IN VARCHAR2, p_alert_id IN NUMBER,
                              p_note IN VARCHAR2);
  PROCEDURE close_alert(p_user IN VARCHAR2, p_alert_id IN NUMBER);
  PROCEDURE set_threshold(p_user IN VARCHAR2, p_level IN VARCHAR2,
                          p_min IN NUMBER, p_max IN NUMBER);
END rules_pkg;
/

CREATE OR REPLACE PACKAGE BODY rules_pkg AS

  PROCEDURE reject(p_id IN VARCHAR2, p_date IN DATE, p_mag IN NUMBER,
                   p_reason IN VARCHAR2) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    INSERT INTO rejected_rows (usgs_id, raw_date, raw_magnitude, reject_reason)
    VALUES (p_id, TO_CHAR(p_date, 'YYYY-MM-DD'), TO_CHAR(p_mag), p_reason);
    COMMIT;
  END reject;

  PROCEDURE add_event(p_user IN VARCHAR2, p_usgs_id IN VARCHAR2,
                      p_date IN DATE, p_lat IN NUMBER, p_lon IN NUMBER,
                      p_depth IN NUMBER, p_magnitude IN NUMBER,
                      p_mag_type IN VARCHAR2, p_location IN VARCHAR2) IS
    v_count    NUMBER;
    v_region   NUMBER;
    v_code     VARCHAR2(10) := UPPER(TRIM(p_mag_type));
    v_reg_name VARCHAR2(200);
  BEGIN
    security_pkg.check_access(p_user, 'LOAD_DATA');

    -- Rule 1: magnitude and depth
    IF p_magnitude IS NULL OR p_magnitude < 0 OR p_magnitude > 10 THEN
      reject(p_usgs_id, p_date, p_magnitude, 'magnitude out of range 0-10');
      RAISE_APPLICATION_ERROR(-20201,
        'Rule 1: magnitude must be between 0 and 10.');
    END IF;
    IF p_depth IS NOT NULL AND p_depth < 0 THEN
      reject(p_usgs_id, p_date, p_magnitude, 'negative depth');
      RAISE_APPLICATION_ERROR(-20202, 'Rule 1: depth cannot be negative.');
    END IF;

    -- Rule 2: coordinates
    IF p_lat IS NULL OR p_lat NOT BETWEEN -90 AND 90
       OR p_lon IS NULL OR p_lon NOT BETWEEN -180 AND 180 THEN
      reject(p_usgs_id, p_date, p_magnitude, 'invalid coordinates');
      RAISE_APPLICATION_ERROR(-20203,
        'Rule 2: latitude must be -90 to 90 and longitude -180 to 180.');
    END IF;

    -- Rule 3: duplicate id
    SELECT COUNT(*) INTO v_count FROM earthquake_events WHERE usgs_id = p_usgs_id;
    IF v_count > 0 THEN
      reject(p_usgs_id, p_date, p_magnitude, 'duplicate usgs_id');
      RAISE_APPLICATION_ERROR(-20204,
        'Rule 3: event ' || p_usgs_id || ' already exists and was rejected.');
    END IF;

    -- region from the 10 degree grid (created if new)
    v_reg_name := cleaning_helpers_pkg.grid_name(p_lat, p_lon);
    BEGIN
      SELECT region_id INTO v_region FROM regions WHERE region_name = v_reg_name;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      INSERT INTO regions (region_name) VALUES (v_reg_name)
      RETURNING region_id INTO v_region;
    END;

    IF v_code IS NOT NULL THEN
      BEGIN
        INSERT INTO magnitude_types (mag_type_code, description)
        VALUES (v_code, 'Magnitude type ' || v_code);
      EXCEPTION WHEN DUP_VAL_ON_INDEX THEN NULL;
      END;
    END IF;

    INSERT INTO earthquake_events
      (usgs_id, event_date, latitude, longitude, depth_km, depth_missing,
       magnitude, mag_type_code, region_id, location_desc, review_status)
    VALUES
      (p_usgs_id, p_date, p_lat, p_lon, p_depth,
       CASE WHEN p_depth IS NULL THEN 'Y' ELSE 'N' END,
       p_magnitude, v_code, v_region, p_location, 'reviewed');
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('Event ' || p_usgs_id || ' added (magnitude '
                         || p_magnitude || ').');
  END add_event;

  PROCEDURE acknowledge_alert(p_user IN VARCHAR2, p_alert_id IN NUMBER,
                              p_note IN VARCHAR2) IS
    v_status VARCHAR2(15);
    v_uid    NUMBER;
  BEGIN
    security_pkg.check_access(p_user, 'ACKNOWLEDGE_ALERT');

    -- Rule 5: a response note is required
    IF p_note IS NULL OR TRIM(p_note) IS NULL THEN
      RAISE_APPLICATION_ERROR(-20205,
        'Rule 5: a response note is required to acknowledge an alert.');
    END IF;

    BEGIN
      SELECT status INTO v_status FROM alerts WHERE alert_id = p_alert_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20206, 'Alert ' || p_alert_id || ' does not exist.');
    END;

    IF v_status <> 'OPEN' THEN
      RAISE_APPLICATION_ERROR(-20207,
        'Alert ' || p_alert_id || ' is already ' || v_status || '.');
    END IF;

    SELECT user_id INTO v_uid FROM users WHERE username = p_user;
    UPDATE alerts
    SET    status = 'ACKNOWLEDGED', acknowledged_by = v_uid,
           acknowledged_at = SYSTIMESTAMP, response_note = p_note
    WHERE  alert_id = p_alert_id;
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('Alert ' || p_alert_id || ' acknowledged by ' || p_user || '.');
  END acknowledge_alert;

  PROCEDURE close_alert(p_user IN VARCHAR2, p_alert_id IN NUMBER) IS
    v_status VARCHAR2(15);
    v_note   VARCHAR2(500);
  BEGIN
    security_pkg.check_access(p_user, 'CLOSE_ALERT');

    BEGIN
      SELECT status, response_note INTO v_status, v_note
      FROM alerts WHERE alert_id = p_alert_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20206, 'Alert ' || p_alert_id || ' does not exist.');
    END;

    -- Rule 5: cannot close without a response note
    IF v_note IS NULL THEN
      RAISE_APPLICATION_ERROR(-20208,
        'Rule 5: an alert cannot be closed without a response note.');
    END IF;
    IF v_status <> 'ACKNOWLEDGED' THEN
      RAISE_APPLICATION_ERROR(-20209,
        'Only an acknowledged alert can be closed (current status: ' || v_status || ').');
    END IF;

    UPDATE alerts SET status = 'CLOSED' WHERE alert_id = p_alert_id;
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('Alert ' || p_alert_id || ' closed.');
  END close_alert;

  PROCEDURE set_threshold(p_user IN VARCHAR2, p_level IN VARCHAR2,
                          p_min IN NUMBER, p_max IN NUMBER) IS
  BEGIN
    security_pkg.check_access(p_user, 'SET_THRESHOLD');

    IF p_min IS NULL OR p_max IS NULL OR p_min >= p_max THEN
      RAISE_APPLICATION_ERROR(-20210,
        'The minimum magnitude must be lower than the maximum.');
    END IF;

    UPDATE alert_levels SET min_magnitude = p_min, max_magnitude = p_max
    WHERE level_name = UPPER(p_level);
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20211, 'Alert level ' || p_level || ' does not exist.');
    END IF;
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('Level ' || UPPER(p_level) || ' now covers '
                         || p_min || ' to ' || p_max || '.');
  END set_threshold;

END rules_pkg;
/

SHOW ERRORS