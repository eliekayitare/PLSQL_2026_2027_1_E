-- =====================================================================
-- JetTurn tests for triggers.
-- Run this after 05_triggers.sql. Enable DBMS Output first.
-- Uses hardcoded test flight ids 11 and 12.
-- =====================================================================

SET SERVEROUTPUT ON;

PROMPT
PROMPT ================ Reset state for test flights 11 and 12 ================
DELETE FROM flight_delays    WHERE flight_id IN (11, 12);
DELETE FROM flight_tasks     WHERE flight_id IN (11, 12);
DELETE FROM gate_assignments WHERE flight_id IN (11, 12);
DELETE FROM boarding_status  WHERE flight_id IN (11, 12);
DELETE FROM alerts           WHERE flight_id IN (11, 12);
UPDATE flights
SET    international_flag = 'N',
       turnaround_target_min = 60,
       flight_status = 'SCHEDULED',
       delay_flag = 0
WHERE  flight_id IN (11, 12);
COMMIT;

PROMPT
PROMPT ================ Log in as admin ================
BEGIN jetturn_session.login('hornella_admin', 'pass123'); END;
/

PROMPT
PROMPT ============ TRIGGER 1: Tight turnaround alert ============
UPDATE flights
SET    international_flag = 'Y',
       turnaround_target_min = 35
WHERE  flight_id = 11;
COMMIT;

SELECT alert_type, priority, message
FROM   alerts WHERE flight_id = 11;

PROMPT
PROMPT ============ TRIGGER 2 and 3: Delay escalation + delay flag ============
DECLARE
  v_fid NUMBER := 12;
BEGIN
  jetturn_session.login('coord_02', 'pass123');
  jetturn_core.start_task(v_fid, 'REFUEL');

  UPDATE flight_tasks
  SET    started_at = SYSDATE - 45/1440
  WHERE  flight_id = v_fid AND task_type_code = 'REFUEL';
  COMMIT;

  jetturn_core.complete_task(v_fid, 'REFUEL');
END;
/

PROMPT
PROMPT -- Delay rows auto-logged for flight 12:
SELECT delay_code, minutes_over, logged_by
FROM   flight_delays WHERE flight_id = 12;

PROMPT
PROMPT -- delay_flag on flight 12:
SELECT flight_id, delay_flag FROM flights WHERE flight_id = 12;

PROMPT
PROMPT ============ TRIGGER 4: Block boarding revert ============
BEGIN
  jetturn_session.login('hornella_admin', 'pass123');
  MERGE INTO boarding_status bs
  USING (SELECT 11 AS fid FROM dual) src ON (bs.flight_id = src.fid)
  WHEN MATCHED THEN UPDATE SET status = 'OPEN'
  WHEN NOT MATCHED THEN INSERT (flight_id, status, opened_at, opened_by)
                       VALUES (11, 'OPEN', SYSDATE, jetturn_session.current_staff_id);
  COMMIT;

  UPDATE boarding_status SET status = 'LOCKED' WHERE flight_id = 11;
EXCEPTION
  WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('[BLOCKED] '||SQLERRM);
END;
/

PROMPT
PROMPT ============ TRIGGER 5: Audit a gate override ============
BEGIN
  jetturn_session.login('dispatch_02', 'pass123');
  BEGIN
    jetturn_core.assign_gate(12, 'B1', 700, 740);
  EXCEPTION WHEN OTHERS THEN NULL;
  END;
  UPDATE gate_assignments SET gate_code = 'B2' WHERE flight_id = 12 AND ROWNUM = 1;
  COMMIT;
END;
/

PROMPT
PROMPT -- Audit entries for GATE_OVERRIDE:
SELECT action_type, old_value, new_value, performed_by, notes
FROM   audit_log WHERE action_type = 'GATE_OVERRIDE';

PROMPT
PROMPT ============ TRIGGER 6: Audit a flight status change ============
BEGIN
  jetturn_session.login('hornella_admin', 'pass123');
  UPDATE flights SET flight_status = 'DEPARTED' WHERE flight_id = 12;
  COMMIT;
END;
/

PROMPT
PROMPT -- Audit entries for FLIGHT_CHANGE:
SELECT action_type, old_value, new_value, performed_by, notes
FROM   audit_log WHERE action_type = 'FLIGHT_CHANGE';

PROMPT
PROMPT ============ TRIGGER 7: Audit a staff status change ============
BEGIN
  jetturn_session.login('hornella_admin', 'pass123');
  UPDATE staff SET status = 'SUSPENDED' WHERE username = 'coord_13';
  COMMIT;
  UPDATE staff SET status = 'ACTIVE'    WHERE username = 'coord_13';
  COMMIT;
END;
/

PROMPT
PROMPT -- Audit entries for STAFF_STATUS:
SELECT action_type, old_value, new_value, performed_by, notes
FROM   audit_log WHERE action_type = 'STAFF_STATUS';

PROMPT
PROMPT ============ FULL TRIGGER FIRING SUMMARY ============
SELECT
  (SELECT COUNT(*) FROM alerts         WHERE alert_type='TIGHT_TURNAROUND') AS tight_turn_alerts,
  (SELECT COUNT(*) FROM flight_delays  WHERE logged_by='SYSTEM')            AS auto_logged_delays,
  (SELECT COUNT(*) FROM flights        WHERE delay_flag=1)                  AS flights_with_delay_flag,
  (SELECT COUNT(*) FROM audit_log)                                          AS total_audit_rows
FROM dual;

PROMPT
PROMPT ================ END OF TRIGGER TESTS ================
