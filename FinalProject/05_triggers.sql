-- =====================================================================
-- JetTurn: Single-Airline Aircraft Turnaround & Gate Readiness System
-- Author : Murerwa Hornella (ID 28229, Group E)
-- Course : INSY 8311 Database Development with PL/SQL
-- File   : 05_triggers.sql
-- =====================================================================

-- ------------------- AUTOMATIC ACTION TRIGGERS -----------------------

-- Trigger 1: Raise a HIGH-priority alert when an international flight is
-- scheduled with a turnaround window under 40 minutes.
CREATE OR REPLACE TRIGGER trg_alert_tight_turnaround
AFTER INSERT OR UPDATE OF turnaround_target_min, international_flag ON flights
FOR EACH ROW
WHEN (NEW.international_flag = 'Y' AND NEW.turnaround_target_min < 40)
BEGIN
  INSERT INTO alerts (alert_id, alert_type, flight_id, priority, message, created_at)
  VALUES (
    seq_alerts.NEXTVAL, 'TIGHT_TURNAROUND', :NEW.flight_id, 'HIGH',
    'International flight '||:NEW.flight_number||' has '||
    :NEW.turnaround_target_min||'-min turnaround (below 40-min threshold).',
    SYSDATE
  );
END;
/

-- Trigger 2: When a REFUEL or CATER task is completed, if its actual
-- duration ran more than 10 minutes past target, insert a delay code.
CREATE OR REPLACE TRIGGER trg_auto_delay_escalation
AFTER UPDATE OF completed_at ON flight_tasks
FOR EACH ROW
WHEN (NEW.completed_at IS NOT NULL AND OLD.completed_at IS NULL
      AND NEW.task_type_code IN ('REFUEL','CATER'))
DECLARE
  v_target  NUMBER;
  v_elapsed NUMBER;
  v_code    VARCHAR2(5);
BEGIN
  SELECT target_minutes INTO v_target
  FROM   ground_task_types WHERE task_type_code = :NEW.task_type_code;

  v_elapsed := ROUND((:NEW.completed_at - :NEW.started_at) * 24 * 60, 1);

  IF v_elapsed > v_target + 10 THEN
    v_code := CASE :NEW.task_type_code WHEN 'REFUEL' THEN 'RF01' ELSE 'CT01' END;
    INSERT INTO flight_delays (delay_id, flight_id, delay_code,
                               minutes_over, logged_at, logged_by)
    VALUES (seq_flight_delays.NEXTVAL, :NEW.flight_id, v_code,
            v_elapsed - v_target, SYSDATE, 'SYSTEM');
  END IF;
END;
/

-- Trigger 3: Any new delay row automatically flips the flight's delay_flag.
CREATE OR REPLACE TRIGGER trg_update_flight_delay_flag
AFTER INSERT ON flight_delays
FOR EACH ROW
BEGIN
  UPDATE flights
  SET    delay_flag = 1
  WHERE  flight_id = :NEW.flight_id
  AND    delay_flag = 0;
END;
/

-- Trigger 4: Block illegal boarding state transitions.
CREATE OR REPLACE TRIGGER trg_block_boarding_revert
BEFORE UPDATE OF status ON boarding_status
FOR EACH ROW
BEGIN
  IF :OLD.status = 'OPEN' AND :NEW.status = 'LOCKED' THEN
    RAISE_APPLICATION_ERROR(-20130,
      'Cannot revert boarding from OPEN to LOCKED for flight '||:OLD.flight_id);
  END IF;
  IF :OLD.status = 'CLOSED' AND :NEW.status IN ('OPEN','LOCKED') THEN
    RAISE_APPLICATION_ERROR(-20131,
      'Cannot re-open CLOSED boarding for flight '||:OLD.flight_id);
  END IF;
END;
/

-- ------------------- HISTORY / AUDIT TRIGGERS ------------------------

-- Trigger 5: Audit every gate assignment change.
CREATE OR REPLACE TRIGGER trg_audit_gate_update
AFTER UPDATE ON gate_assignments
FOR EACH ROW
BEGIN
  INSERT INTO audit_log (audit_id, action_type, table_name, record_id,
                         old_value, new_value, performed_by, performed_at, notes)
  VALUES (
    seq_audit_log.NEXTVAL, 'GATE_OVERRIDE', 'GATE_ASSIGNMENTS',
    TO_CHAR(:OLD.assignment_id),
    'gate='||:OLD.gate_code||' window='||:OLD.window_start_min||'-'||:OLD.window_end_min,
    'gate='||:NEW.gate_code||' window='||:NEW.window_start_min||'-'||:NEW.window_end_min,
    jetturn_session.current_staff_id, SYSDATE,
    'Gate assignment modified by '||NVL(jetturn_session.current_username, USER)
  );
END;
/

-- Trigger 6: Audit flight status / tail number changes.
CREATE OR REPLACE TRIGGER trg_audit_flight_change
AFTER UPDATE OF flight_status, tail_number ON flights
FOR EACH ROW
BEGIN
  INSERT INTO audit_log (audit_id, action_type, table_name, record_id,
                         old_value, new_value, performed_by, performed_at, notes)
  VALUES (
    seq_audit_log.NEXTVAL, 'FLIGHT_CHANGE', 'FLIGHTS',
    TO_CHAR(:OLD.flight_id),
    'status='||:OLD.flight_status||' tail='||:OLD.tail_number,
    'status='||:NEW.flight_status||' tail='||:NEW.tail_number,
    jetturn_session.current_staff_id, SYSDATE,
    'Flight record modified by '||NVL(jetturn_session.current_username, USER)
  );
END;
/

-- Trigger 7: Audit staff status changes (activate, suspend, reinstate).
CREATE OR REPLACE TRIGGER trg_audit_staff_change
AFTER UPDATE OF status ON staff
FOR EACH ROW
BEGIN
  INSERT INTO audit_log (audit_id, action_type, table_name, record_id,
                         old_value, new_value, performed_by, performed_at, notes)
  VALUES (
    seq_audit_log.NEXTVAL, 'STAFF_STATUS', 'STAFF',
    TO_CHAR(:OLD.staff_id),
    :OLD.status, :NEW.status,
    jetturn_session.current_staff_id, SYSDATE,
    'Staff '||:OLD.username||' status changed by '||NVL(jetturn_session.current_username, USER)
  );
END;
/

-- Verify all triggers are enabled and compiled.
SELECT trigger_name, trigger_type, triggering_event, table_name, status
FROM   user_triggers
WHERE  trigger_name LIKE 'TRG_%'
ORDER  BY trigger_name;
