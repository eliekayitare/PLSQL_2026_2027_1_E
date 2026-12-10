-- =====================================================================
-- 08_triggers.sql        
-- AUTOMATIC ACTIONS (4)
--   1. trg_hourly_fill   fills the level and the confidence of an hourly average (calculated value)
--   2. trg_alert_on_stat  creates an alert when an hourly average reaches a high level
--   3. trg_alert_status   checks the alert steps (OPEN > ACKNOWLEDGED > CLOSED) and fills who and when
--   4. trg_subscription_check  blocks an inactive account from following an area
-- HISTORY (who, what, when) written into audit_log
--   5. trg_audit_alerts   6. trg_audit_thresholds   7. trg_audit_users   8. trg_audit_sensors
-- =====================================================================

-- 1. AUTOMATIC: fill a calculated value
CREATE OR REPLACE TRIGGER trg_hourly_fill
BEFORE INSERT OR UPDATE OF avg_pm25, reading_count ON hourly_area_stats
FOR EACH ROW
BEGIN
  :NEW.category_id := pkg_aqi.category_of(:NEW.avg_pm25);
  IF :NEW.reading_count >= pkg_rules.c_min_readings_per_hour THEN
    :NEW.confidence := 'NORMAL';
  ELSE
    :NEW.confidence := 'LOW';        
  END IF;
END trg_hourly_fill;
/

-- 2. AUTOMATIC: create an alert when a limit is crossed
CREATE OR REPLACE TRIGGER trg_alert_on_stat
AFTER INSERT ON hourly_area_stats
FOR EACH ROW
DECLARE
  v_level  aqi_categories.alert_level%TYPE;
  v_open   NUMBER;
BEGIN
  IF :NEW.confidence = 'NORMAL' THEN
    SELECT alert_level INTO v_level FROM aqi_categories WHERE category_id = :NEW.category_id;

    IF v_level >= pkg_rules.c_alert_level THEN
  SELECT COUNT(*) INTO v_open
  FROM alerts
  WHERE area_id = :NEW.area_id AND status <> 'CLOSED';

      IF v_open = 0 THEN                      -- never two open alerts for the same area
  INSERT INTO alerts (area_id, stat_id, category_id, avg_pm25, source)
  VALUES (:NEW.area_id, :NEW.stat_id, :NEW.category_id, :NEW.avg_pm25, 'MEASURED');
  END IF;
END IF;
  END IF;
END trg_alert_on_stat;
/

-- 3. AUTOMATIC: block a wrong step, and fill who and when
CREATE OR REPLACE TRIGGER trg_alert_status
BEFORE UPDATE OF status ON alerts
FOR EACH ROW
BEGIN
  IF :OLD.status = 'CLOSED' AND :NEW.status <> 'CLOSED' THEN
    RAISE_APPLICATION_ERROR(-20006, 'Alert ' || :OLD.alert_id || ' is already CLOSED and cannot change.');
  ELSIF :OLD.status = 'OPEN' AND :NEW.status = 'CLOSED' THEN
    RAISE_APPLICATION_ERROR(-20006, 'Alert ' || :OLD.alert_id || ' must be ACKNOWLEDGED before it is closed.');
  ELSIF :NEW.status = 'OPEN' AND :OLD.status <> 'OPEN' THEN
    RAISE_APPLICATION_ERROR(-20006, 'Alert ' || :OLD.alert_id || ' cannot be reopened.');
  END IF;

  IF :NEW.status <> :OLD.status THEN
    :NEW.handled_by := pkg_security.g_user_id;    
    :NEW.handled_at := SYSTIMESTAMP;
  END IF;
END trg_alert_status;
/

-- 4. AUTOMATIC: block an action that breaks a rule (even when SQL is used directly)
CREATE OR REPLACE TRIGGER trg_subscription_check
BEFORE INSERT ON alert_subscriptions
FOR EACH ROW
DECLARE
  v_status  app_users.status%TYPE;
BEGIN
  SELECT status INTO v_status FROM app_users WHERE user_id = :NEW.user_id;
  IF v_status <> 'ACTIVE' THEN
    RAISE_APPLICATION_ERROR(-20001, 'Your account is inactive. Contact the admin.');
  END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20003, 'Unknown user. Access denied.');
END trg_subscription_check;
/

-- 5. HISTORY: alerts (created, acknowledged, closed)
CREATE OR REPLACE TRIGGER trg_audit_alerts
AFTER INSERT OR UPDATE ON alerts
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value)
    VALUES (pkg_security.g_user_id, 'CREATE_ALERT', 'ALERTS', :NEW.alert_id, NULL,
     'area ' || :NEW.area_id || ', PM2.5 ' || :NEW.avg_pm25 || ', ' || :NEW.status);
  ELSIF :OLD.status <> :NEW.status THEN
    INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value)
    VALUES (pkg_security.g_user_id,
    CASE :NEW.status WHEN 'ACKNOWLEDGED' THEN 'ACKNOWLEDGE' WHEN 'CLOSED' THEN 'CLOSE' ELSE 'STATUS_CHANGE' END,
    'ALERTS', :NEW.alert_id, :OLD.status, :NEW.status);
  END IF;
END trg_audit_alerts;
/

-- 6. HISTORY: threshold changes
CREATE OR REPLACE TRIGGER trg_audit_thresholds
AFTER UPDATE OF pm25_min ON aqi_categories
FOR EACH ROW
BEGIN
  INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value)
  VALUES (pkg_security.g_user_id, 'EDIT_THRESHOLD', 'AQI_CATEGORIES', :NEW.category_id,
          :OLD.category_name || ' starts at ' || :OLD.pm25_min,
          :NEW.category_name || ' starts at ' || :NEW.pm25_min);
END trg_audit_thresholds;
/

-- 7. HISTORY: user status or role changes
CREATE OR REPLACE TRIGGER trg_audit_users
AFTER UPDATE OF status, role_id ON app_users
FOR EACH ROW
BEGIN
  INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value)
  VALUES (pkg_security.g_user_id, 'CHANGE_USER', 'APP_USERS', :NEW.user_id,
          :OLD.username || ': ' || :OLD.status || ', role ' || :OLD.role_id,
          :NEW.username || ': ' || :NEW.status || ', role ' || :NEW.role_id);
END trg_audit_users;
/

-- 8. HISTORY: sensor status changes
CREATE OR REPLACE TRIGGER trg_audit_sensors
AFTER UPDATE OF status ON sensors
FOR EACH ROW
BEGIN
  INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value)
  VALUES (pkg_security.g_user_id, 'CHANGE_SENSOR', 'SENSORS', :NEW.sensor_id,
          :OLD.device_code || ': ' || :OLD.status, :NEW.device_code || ': ' || :NEW.status);
END trg_audit_sensors;
/



