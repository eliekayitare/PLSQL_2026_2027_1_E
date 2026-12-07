-- =============================================================
-- Final Project | Phase 8 : triggers
-- Author : Keza Edwina | ID: 28073
-- =============================================================
-- Project : Global Earthquake Monitoring and Alert System
-- Run as  : quake_owner (connection QUAKE_DB), service XEPDB1
-- Purpose : automatic actions (alerts, validation) and history
-- =============================================================

SET SERVEROUTPUT ON

-- 1. Create an alert automatically for a new earthquake
CREATE OR REPLACE TRIGGER trg_event_alert
AFTER INSERT ON earthquake_events
FOR EACH ROW
WHEN (NEW.magnitude >= 5)
DECLARE
  v_level NUMBER;
BEGIN
  SELECT level_id INTO v_level
  FROM   alert_levels
  WHERE  :NEW.magnitude >= min_magnitude AND :NEW.magnitude < max_magnitude;

  INSERT INTO alerts (event_id, level_id, status)
  VALUES (:NEW.event_id, v_level, 'OPEN');
END trg_event_alert;
/

-- 2. Fill the magnitude class automatically when it is empty
CREATE OR REPLACE TRIGGER trg_event_class
BEFORE INSERT ON earthquake_events
FOR EACH ROW
WHEN (NEW.magnitude_class IS NULL)
BEGIN
  :NEW.magnitude_class :=
    CASE
      WHEN :NEW.magnitude >= 8 THEN 'Great (M8+)'
      WHEN :NEW.magnitude >= 7 THEN 'Major (M7-7.9)'
      WHEN :NEW.magnitude >= 6 THEN 'Strong (M6-6.9)'
      WHEN :NEW.magnitude >= 5 THEN 'Moderate (M5-5.9)'
      ELSE 'Light (M4.5-4.9)'
    END;
END trg_event_class;
/

-- 3. History of every change to events
CREATE OR REPLACE TRIGGER trg_event_audit
AFTER INSERT OR UPDATE OR DELETE ON earthquake_events
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    INSERT INTO audit_log (table_name, action, record_id, new_value)
    VALUES ('EARTHQUAKE_EVENTS', 'INSERT', :NEW.usgs_id,
            'magnitude=' || :NEW.magnitude || ', depth=' || :NEW.depth_km);
  ELSIF UPDATING THEN
    INSERT INTO audit_log (table_name, action, record_id, old_value, new_value)
    VALUES ('EARTHQUAKE_EVENTS', 'UPDATE', :OLD.usgs_id,
            'magnitude=' || :OLD.magnitude || ', depth=' || :OLD.depth_km,
            'magnitude=' || :NEW.magnitude || ', depth=' || :NEW.depth_km);
  ELSE
    INSERT INTO audit_log (table_name, action, record_id, old_value)
    VALUES ('EARTHQUAKE_EVENTS', 'DELETE', :OLD.usgs_id,
            'magnitude=' || :OLD.magnitude || ', depth=' || :OLD.depth_km);
  END IF;
END trg_event_audit;
/

-- 4. History of every alert status change
CREATE OR REPLACE TRIGGER trg_alert_audit
AFTER INSERT OR UPDATE OF status ON alerts
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    INSERT INTO audit_log (table_name, action, record_id, new_value)
    VALUES ('ALERTS', 'INSERT', TO_CHAR(:NEW.alert_id), 'status=' || :NEW.status);
  ELSE
    INSERT INTO audit_log (table_name, action, record_id, old_value, new_value)
    VALUES ('ALERTS', 'UPDATE', TO_CHAR(:NEW.alert_id),
            'status=' || :OLD.status, 'status=' || :NEW.status);
  END IF;
END trg_alert_audit;
/

-- 5. Block closing an alert that has no response note
CREATE OR REPLACE TRIGGER trg_alert_close_check
BEFORE UPDATE OF status ON alerts
FOR EACH ROW
WHEN (NEW.status = 'CLOSED')
BEGIN
  IF :NEW.response_note IS NULL THEN
    RAISE_APPLICATION_ERROR(-20301,
      'An alert cannot be closed without a response note.');
  END IF;
END trg_alert_close_check;
/

SHOW ERRORS