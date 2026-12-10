-- =====================================================================
-- 07_pkg_alerts_admin.sql       
--   pkg_alerts  open / acknowledge / close alerts, and a citizen follows an area
--   pkg_admin   admin changes a user's status, technician changes a sensor's status
-- Every procedure asks pkg_security FIRST. Rules that break give our own ORA-200xx message.
-- =====================================================================

CREATE OR REPLACE PACKAGE pkg_alerts AS
  PROCEDURE open_alert         (p_user_id IN NUMBER, p_area_id IN NUMBER, p_pm25 IN NUMBER);
  PROCEDURE acknowledge_alert  (p_user_id IN NUMBER, p_alert_id IN NUMBER);
  PROCEDURE close_alert   (p_user_id IN NUMBER, p_alert_id IN NUMBER);
  PROCEDURE subscribe     (p_user_id IN NUMBER, p_area_id IN NUMBER);
END pkg_alerts;
/

CREATE OR REPLACE PACKAGE BODY pkg_alerts AS

  PROCEDURE open_alert (p_user_id IN NUMBER, p_area_id IN NUMBER, p_pm25 IN NUMBER) IS
    v_exists   NUMBER;
    v_open_id  alerts.alert_id%TYPE;
  BEGIN
    pkg_security.check_access(p_user_id, 'OPEN_ALERT');

    SELECT COUNT(*) INTO v_exists FROM grid_areas WHERE area_id = p_area_id;
    IF v_exists = 0 THEN
      RAISE_APPLICATION_ERROR(-20004, 'Area ' || p_area_id || ' does not exist.');
    END IF;

   
    BEGIN
      SELECT alert_id INTO v_open_id
        FROM alerts
       WHERE area_id = p_area_id AND status <> 'CLOSED'
       FETCH FIRST 1 ROW ONLY;
      RAISE_APPLICATION_ERROR(-20005, 'Area ' || p_area_id || ' already has an open alert (alert ' ||
                              v_open_id || '). Close it first.');
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        NULL;    
    END;

    INSERT INTO alerts (area_id, category_id, avg_pm25, source)
    VALUES (p_area_id, pkg_aqi.category_of(p_pm25), p_pm25, 'MEASURED');
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Alert created for area ' || p_area_id || '.');
  END open_alert;


  PROCEDURE acknowledge_alert (p_user_id IN NUMBER, p_alert_id IN NUMBER) IS
  BEGIN
    pkg_security.check_access(p_user_id, 'ACK_ALERT');
    UPDATE alerts SET status = 'ACKNOWLEDGED' WHERE alert_id = p_alert_id;   
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20004, 'Alert ' || p_alert_id || ' does not exist.');
    END IF;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Alert ' || p_alert_id || ' acknowledged.');
  END acknowledge_alert;


  PROCEDURE close_alert (p_user_id IN NUMBER, p_alert_id IN NUMBER) IS
  BEGIN
    pkg_security.check_access(p_user_id, 'CLOSE_ALERT');
    UPDATE alerts SET status = 'CLOSED' WHERE alert_id = p_alert_id;      
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20004, 'Alert ' || p_alert_id || ' does not exist.');
    END IF;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Alert ' || p_alert_id || ' closed.');
  END close_alert;


  PROCEDURE subscribe (p_user_id IN NUMBER, p_area_id IN NUMBER) IS
    v_exists  NUMBER;
  BEGIN
    pkg_security.check_access(p_user_id, 'SUBSCRIBE_ALERTS');

    SELECT COUNT(*) INTO v_exists FROM grid_areas WHERE area_id = p_area_id;
    IF v_exists = 0 THEN
      RAISE_APPLICATION_ERROR(-20004, 'Area ' || p_area_id || ' does not exist.');
    END IF;

    BEGIN
      INSERT INTO alert_subscriptions (user_id, area_id) VALUES (p_user_id, p_area_id);
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN
        RAISE_APPLICATION_ERROR(-20004, 'You already follow area ' || p_area_id || '.');
    END;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('You now follow area ' || p_area_id || '.');
  END subscribe;

END pkg_alerts;
/

CREATE OR REPLACE PACKAGE pkg_admin AS
  PROCEDURE set_user_status   (p_admin_id IN NUMBER, p_user_id IN NUMBER, p_status IN VARCHAR2);
  PROCEDURE set_sensor_status (p_user_id  IN NUMBER, p_sensor_id IN NUMBER, p_status IN VARCHAR2);
END pkg_admin;
/

CREATE OR REPLACE PACKAGE BODY pkg_admin AS

  PROCEDURE set_user_status (p_admin_id IN NUMBER, p_user_id IN NUMBER, p_status IN VARCHAR2) IS
  BEGIN
    pkg_security.check_access(p_admin_id, 'MANAGE_USERS');

    IF p_status NOT IN ('ACTIVE', 'INACTIVE') THEN
      RAISE_APPLICATION_ERROR(-20004, 'Status must be ACTIVE or INACTIVE.');
    END IF;
    IF p_admin_id = p_user_id AND p_status = 'INACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20004, 'You cannot deactivate your own account.');
    END IF;

    UPDATE app_users SET status = p_status WHERE user_id = p_user_id;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20004, 'User ' || p_user_id || ' does not exist.');
    END IF;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('User ' || p_user_id || ' is now ' || p_status || '.');
  END set_user_status;


  PROCEDURE set_sensor_status (p_user_id IN NUMBER, p_sensor_id IN NUMBER, p_status IN VARCHAR2) IS
  BEGIN
    pkg_security.check_access(p_user_id, 'FLAG_SENSOR');

    IF p_status NOT IN ('ACTIVE', 'FAULTY') THEN
      RAISE_APPLICATION_ERROR(-20004, 'Sensor status must be ACTIVE or FAULTY.');
    END IF;

    UPDATE sensors SET status = p_status WHERE sensor_id = p_sensor_id;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20004, 'Sensor ' || p_sensor_id || ' does not exist.');
    END IF;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Sensor ' || p_sensor_id || ' is now ' || p_status || '.');
  END set_sensor_status;

END pkg_admin;
/


