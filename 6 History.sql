-- Changed_at is filled automatically
ALTER TABLE Audit_log MODIFY (Changed_at DEFAULT SYSTIMESTAMP);
--------------------------------------------------------------------------------
-- 1. View: who, what, when (user name and role shown when the actor is an app user)
---------------------------------------------------------------------------------
SET SERVEROUTPUT ON;
CREATE OR REPLACE VIEW v_audit_history AS
SELECT a.Log_id,
       a.Changed_at                      AS when_changed,
       NVL(u.User_name, a.Changed_by)    AS who,
       NVL(u.Role, 'Database user')      AS who_role,
       a.Action                          AS what,
       a.Table_name,
       a.Record_key,
       a.Old_value,
       a.New_value
FROM Audit_log a
LEFT JOIN App_user u ON TO_CHAR(u.User_id) = a.Changed_by;

-- ---------------------------------------------------------------------
-- 2. Package pkg_audit
-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_audit AS
  FUNCTION  via_package RETURN BOOLEAN;
  PROCEDURE diff(p_old IN OUT VARCHAR2, p_new IN OUT VARCHAR2,
                 p_col VARCHAR2, p_o VARCHAR2, p_n VARCHAR2);
  PROCEDURE log_direct(p_table VARCHAR2, p_key VARCHAR2, p_action VARCHAR2,
                       p_old VARCHAR2, p_new VARCHAR2);
  -- Prints the history of a table, or of one record: who, what, when
  PROCEDURE show_history(p_table VARCHAR2, p_key VARCHAR2 DEFAULT NULL, p_limit NUMBER DEFAULT 20);
END pkg_audit;
/

CREATE OR REPLACE PACKAGE BODY pkg_audit AS
  FUNCTION via_package RETURN BOOLEAN IS
    l_stack VARCHAR2(4000) := UPPER(DBMS_UTILITY.FORMAT_CALL_STACK);
  BEGIN
    RETURN INSTR(l_stack, 'PKG_ACTIONS') > 0
        OR INSTR(l_stack, 'PKG_FARES') > 0
        OR INSTR(l_stack, 'PKG_RULES') > 0
        OR INSTR(l_stack, 'PKG_GTFS_LOAD') > 0;
  END;

  PROCEDURE diff(p_old IN OUT VARCHAR2, p_new IN OUT VARCHAR2,
                 p_col VARCHAR2, p_o VARCHAR2, p_n VARCHAR2) IS
  BEGIN
    IF NOT (p_o = p_n OR (p_o IS NULL AND p_n IS NULL)) THEN
      p_old := p_old || CASE WHEN p_old IS NOT NULL THEN '; ' END || p_col || '=' || p_o;
      p_new := p_new || CASE WHEN p_new IS NOT NULL THEN '; ' END || p_col || '=' || p_n;
    END IF;
  END;

  PROCEDURE log_direct(p_table VARCHAR2, p_key VARCHAR2, p_action VARCHAR2,
                       p_old VARCHAR2, p_new VARCHAR2) IS
  BEGIN
    IF pkg_rules.g_bulk_load OR via_package THEN
      RETURN;
    END IF;
    pkg_rules.log_audit(p_table, p_key, p_action, p_old, p_new, SYS_CONTEXT('USERENV', 'SESSION_USER'));
  END;

  PROCEDURE show_history(p_table VARCHAR2, p_key VARCHAR2 DEFAULT NULL, p_limit NUMBER DEFAULT 20) IS
    n NUMBER := 0;
  BEGIN
    DBMS_OUTPUT.PUT_LINE('=== HISTORY OF ' || UPPER(p_table) || NVL2(p_key, ' ' || p_key, '') || ' ===');
    DBMS_OUTPUT.PUT_LINE(RPAD('when', 18) || RPAD('who', 18) || RPAD('what', 9) || RPAD('record', 14) || 'old -> new');
    FOR h IN (SELECT * FROM (SELECT * FROM v_audit_history
                             WHERE Table_name = UPPER(p_table)
                               AND (p_key IS NULL OR Record_key = p_key)
                             ORDER BY Log_id DESC)
              WHERE ROWNUM <= p_limit) LOOP
      n := n + 1;
      DBMS_OUTPUT.PUT_LINE(RPAD(TO_CHAR(h.when_changed, 'DD-MON-YY HH24:MI'), 18)
                           || RPAD(SUBSTR(h.who, 1, 16), 18)
                           || RPAD(h.what, 9) || RPAD(SUBSTR(h.Record_key, 1, 12), 14)
                           || NVL(h.Old_value, '-') || ' -> ' || NVL(h.New_value, '-'));
    END LOOP;
    IF n = 0 THEN
      DBMS_OUTPUT.PUT_LINE('No history found.');
    END IF;
  END;
END pkg_audit;
/

----------------------------------------------------------------------
-- 3. Triggers: history of direct changes
----------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_audit_route
AFTER INSERT OR UPDATE OR DELETE ON Route
FOR EACH ROW
DECLARE
  l_old VARCHAR2(500); l_new VARCHAR2(500);
BEGIN
  IF INSERTING THEN
    pkg_audit.log_direct('ROUTE', :NEW.Route_id, 'INSERT', NULL,
      'agency=' || :NEW.Agency_id || '; name=' || :NEW.Route_name || '; type=' || :NEW.Route_type);
  ELSIF DELETING THEN
    pkg_audit.log_direct('ROUTE', :OLD.Route_id, 'DELETE',
      'agency=' || :OLD.Agency_id || '; name=' || :OLD.Route_name || '; type=' || :OLD.Route_type, NULL);
  ELSE
    pkg_audit.diff(l_old, l_new, 'agency', :OLD.Agency_id, :NEW.Agency_id);
    pkg_audit.diff(l_old, l_new, 'name',   :OLD.Route_name, :NEW.Route_name);
    pkg_audit.diff(l_old, l_new, 'type',   :OLD.Route_type, :NEW.Route_type);
    IF l_old IS NOT NULL THEN
      pkg_audit.log_direct('ROUTE', :NEW.Route_id, 'UPDATE', l_old, l_new);
    END IF;
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_audit_trip
AFTER INSERT OR UPDATE OR DELETE ON Trip
FOR EACH ROW
DECLARE
  l_old VARCHAR2(500); l_new VARCHAR2(500);
BEGIN
  IF INSERTING THEN
    pkg_audit.log_direct('TRIP', :NEW.Trip_id, 'INSERT', NULL,
      'route=' || :NEW.Route_id || '; service=' || :NEW.Service_id);
  ELSIF DELETING THEN
    pkg_audit.log_direct('TRIP', :OLD.Trip_id, 'DELETE',
      'route=' || :OLD.Route_id || '; service=' || :OLD.Service_id, NULL);
  ELSE
    pkg_audit.diff(l_old, l_new, 'route',     :OLD.Route_id,     :NEW.Route_id);
    pkg_audit.diff(l_old, l_new, 'service',   :OLD.Service_id,   :NEW.Service_id);
    pkg_audit.diff(l_old, l_new, 'headsign',  :OLD.Headsign,     :NEW.Headsign);
    pkg_audit.diff(l_old, l_new, 'direction', :OLD.Direction_id, :NEW.Direction_id);
    IF l_old IS NOT NULL THEN
      pkg_audit.log_direct('TRIP', :NEW.Trip_id, 'UPDATE', l_old, l_new);
    END IF;
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_audit_frequency
AFTER INSERT OR UPDATE OF Start_secs, End_secs, Headway_secs OR DELETE ON Frequency
FOR EACH ROW
DECLARE
  l_old VARCHAR2(500); l_new VARCHAR2(500);
BEGIN
  IF INSERTING THEN
    pkg_audit.log_direct('FREQUENCY', :NEW.Trip_id || '/' || :NEW.Start_secs, 'INSERT', NULL,
      'end=' || :NEW.End_secs || '; headway=' || :NEW.Headway_secs);
  ELSIF DELETING THEN
    pkg_audit.log_direct('FREQUENCY', :OLD.Trip_id || '/' || :OLD.Start_secs, 'DELETE',
      'end=' || :OLD.End_secs || '; headway=' || :OLD.Headway_secs, NULL);
  ELSE
    pkg_audit.diff(l_old, l_new, 'start',   :OLD.Start_secs,   :NEW.Start_secs);
    pkg_audit.diff(l_old, l_new, 'end',     :OLD.End_secs,     :NEW.End_secs);
    pkg_audit.diff(l_old, l_new, 'headway', :OLD.Headway_secs, :NEW.Headway_secs);
    IF l_old IS NOT NULL THEN
      pkg_audit.log_direct('FREQUENCY', :NEW.Trip_id || '/' || :NEW.Start_secs, 'UPDATE', l_old, l_new);
    END IF;
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_audit_stop
AFTER INSERT OR UPDATE OR DELETE ON Stop
FOR EACH ROW
DECLARE
  l_old VARCHAR2(500); l_new VARCHAR2(500);
BEGIN
  IF INSERTING THEN
    pkg_audit.log_direct('STOP', :NEW.Stop_id, 'INSERT', NULL,
      'name=' || :NEW.Stop_name || '; lat=' || :NEW.Stop_lat || '; lon=' || :NEW.Stop_lon);
  ELSIF DELETING THEN
    pkg_audit.log_direct('STOP', :OLD.Stop_id, 'DELETE',
      'name=' || :OLD.Stop_name || '; lat=' || :OLD.Stop_lat || '; lon=' || :OLD.Stop_lon, NULL);
  ELSE
    pkg_audit.diff(l_old, l_new, 'name', :OLD.Stop_name, :NEW.Stop_name);
    pkg_audit.diff(l_old, l_new, 'lat',  :OLD.Stop_lat,  :NEW.Stop_lat);
    pkg_audit.diff(l_old, l_new, 'lon',  :OLD.Stop_lon,  :NEW.Stop_lon);
    IF l_old IS NOT NULL THEN
      pkg_audit.log_direct('STOP', :NEW.Stop_id, 'UPDATE', l_old, l_new);
    END IF;
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_audit_service
AFTER INSERT OR UPDATE OF Start_date, End_date OR DELETE ON Service_Calender
FOR EACH ROW
DECLARE
  l_old VARCHAR2(500); l_new VARCHAR2(500);
BEGIN
  IF INSERTING THEN
    pkg_audit.log_direct('SERVICE_CALENDER', :NEW.Service_id, 'INSERT', NULL,
      TO_CHAR(:NEW.Start_date, 'DD-MON-YYYY') || ' to ' || TO_CHAR(:NEW.End_date, 'DD-MON-YYYY'));
  ELSIF DELETING THEN
    pkg_audit.log_direct('SERVICE_CALENDER', :OLD.Service_id, 'DELETE',
      TO_CHAR(:OLD.Start_date, 'DD-MON-YYYY') || ' to ' || TO_CHAR(:OLD.End_date, 'DD-MON-YYYY'), NULL);
  ELSE
    pkg_audit.diff(l_old, l_new, 'start', TO_CHAR(:OLD.Start_date, 'DD-MON-YYYY'), TO_CHAR(:NEW.Start_date, 'DD-MON-YYYY'));
    pkg_audit.diff(l_old, l_new, 'end',   TO_CHAR(:OLD.End_date,   'DD-MON-YYYY'), TO_CHAR(:NEW.End_date,   'DD-MON-YYYY'));
    IF l_old IS NOT NULL THEN
      pkg_audit.log_direct('SERVICE_CALENDER', :NEW.Service_id, 'UPDATE', l_old, l_new);
    END IF;
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_audit_fare
AFTER INSERT OR UPDATE OR DELETE ON Fare_Attribute
FOR EACH ROW
DECLARE
  l_old VARCHAR2(500); l_new VARCHAR2(500);
BEGIN
  IF INSERTING THEN
    pkg_audit.log_direct('FARE_ATTRIBUTE', :NEW.Fare_id, 'INSERT', NULL,
      'agency=' || :NEW.Agency_id || '; price=' || :NEW.Price);
  ELSIF DELETING THEN
    pkg_audit.log_direct('FARE_ATTRIBUTE', :OLD.Fare_id, 'DELETE',
      'agency=' || :OLD.Agency_id || '; price=' || :OLD.Price, NULL);
  ELSE
    pkg_audit.diff(l_old, l_new, 'price',    :OLD.Price,          :NEW.Price);
    pkg_audit.diff(l_old, l_new, 'agency',   :OLD.Agency_id,      :NEW.Agency_id);
    pkg_audit.diff(l_old, l_new, 'currency', :OLD.Currency,       :NEW.Currency);
    pkg_audit.diff(l_old, l_new, 'payment',  :OLD.Payment_method, :NEW.Payment_method);
    pkg_audit.diff(l_old, l_new, 'transfers',:OLD.Transfers,      :NEW.Transfers);
    IF l_old IS NOT NULL THEN
      pkg_audit.log_direct('FARE_ATTRIBUTE', :NEW.Fare_id, 'UPDATE', l_old, l_new);
    END IF;
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_audit_fare_rule
AFTER INSERT OR DELETE ON Fare_rule
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    pkg_audit.log_direct('FARE_RULE', :NEW.Fare_id || '/' || :NEW.Route_id, 'INSERT', NULL, 'fare rule added');
  ELSE
    pkg_audit.log_direct('FARE_RULE', :OLD.Fare_id || '/' || :OLD.Route_id, 'DELETE', 'fare rule removed', NULL);
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_audit_app_user
AFTER INSERT OR UPDATE OR DELETE ON App_user
FOR EACH ROW
DECLARE
  l_old VARCHAR2(500); l_new VARCHAR2(500);
BEGIN
  IF INSERTING THEN
    pkg_audit.log_direct('APP_USER', TO_CHAR(:NEW.User_id), 'INSERT', NULL,
      :NEW.Role || '/' || :NEW.User_name || '/' || :NEW.Status);
  ELSIF DELETING THEN
    pkg_audit.log_direct('APP_USER', TO_CHAR(:OLD.User_id), 'DELETE',
      :OLD.Role || '/' || :OLD.User_name || '/' || :OLD.Status, NULL);
  ELSE
    pkg_audit.diff(l_old, l_new, 'name',   :OLD.User_name, :NEW.User_name);
    pkg_audit.diff(l_old, l_new, 'role',   :OLD.Role,      :NEW.Role);
    pkg_audit.diff(l_old, l_new, 'agency', :OLD.Agency_id, :NEW.Agency_id);
    pkg_audit.diff(l_old, l_new, 'status', :OLD.Status,    :NEW.Status);
    IF l_old IS NOT NULL THEN
      pkg_audit.log_direct('APP_USER', TO_CHAR(:NEW.User_id), 'UPDATE', l_old, l_new);
    END IF;
  END IF;
END;
/

-- The history itself can never be changed or deleted
CREATE OR REPLACE TRIGGER trg_audit_log_protect
BEFORE UPDATE OR DELETE ON Audit_log
BEGIN
  RAISE_APPLICATION_ERROR(-20017, 'The history (Audit_log) cannot be changed or deleted.');
END;
/

SHOW ERRORS

---------------------------------------------------------------------
--tests
-- the history of the route (who, what, when):
SET SERVEROUTPUT ON SIZE UNLIMITED
EXEC pkg_audit.show_history('ROUTE', '101');
SELECT * FROM v_audit_history ORDER BY Log_id;
