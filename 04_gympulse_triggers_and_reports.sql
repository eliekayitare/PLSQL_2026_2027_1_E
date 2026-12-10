-- ============================================================================
-- Student Name : IZERE UMWALI CHRISTA
-- Student ID   : 28285
-- File         : 04_gympulse_triggers_and_reports.sql
-- Project      : GymPulse Rwanda (INSY 8311 Final Project)
-- Purpose      : Audit triggers on GP_MEMBERS and GP_CLASS_BOOKINGS, plus
--                analytical summary reports
-- ============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

-- 1. Audit trigger on GP_MEMBERS (uses :OLD/:NEW only to avoid mutating table ORA-04091)
CREATE OR REPLACE TRIGGER trg_gp_members_audit
AFTER INSERT OR UPDATE OF member_status, visit_per_week, membership_end_date ON gp_members
FOR EACH ROW
DECLARE
    v_action VARCHAR2(10);
    v_old    VARCHAR2(400);
    v_new    VARCHAR2(400);
    v_rec_id NUMBER;
BEGIN
    IF INSERTING THEN
        v_action := 'INSERT';
        v_rec_id := :NEW.member_id;
        v_old    := NULL;
        v_new    := 'Status=' || :NEW.member_status ||
                    ';Visits=' || NVL(TO_CHAR(:NEW.visit_per_week), 'NULL') ||
                    ';End=' || NVL(TO_CHAR(:NEW.membership_end_date, 'YYYY-MM-DD'), 'NULL');
    ELSE
        v_action := 'UPDATE';
        v_rec_id := :NEW.member_id;
        v_old    := 'Status=' || :OLD.member_status ||
                    ';Visits=' || NVL(TO_CHAR(:OLD.visit_per_week), 'NULL') ||
                    ';End=' || NVL(TO_CHAR(:OLD.membership_end_date, 'YYYY-MM-DD'), 'NULL');
        v_new    := 'Status=' || :NEW.member_status ||
                    ';Visits=' || NVL(TO_CHAR(:NEW.visit_per_week), 'NULL') ||
                    ';End=' || NVL(TO_CHAR(:NEW.membership_end_date, 'YYYY-MM-DD'), 'NULL');
    END IF;

    INSERT INTO gp_audit_log (
        audit_id, actor_user, actor_role, table_name, record_id,
        action_type, old_value, new_value, event_time
    ) VALUES (
        gp_audit_seq.NEXTVAL, USER, 'DB_TRIGGER', 'GP_MEMBERS', v_rec_id,
        v_action, v_old, v_new, SYSTIMESTAMP
    );
END;
/

-- 2. Audit trigger on GP_CLASS_BOOKINGS
CREATE OR REPLACE TRIGGER trg_gp_bookings_audit
AFTER INSERT OR UPDATE OR DELETE ON gp_class_bookings
FOR EACH ROW
DECLARE
    v_action VARCHAR2(10);
    v_rec_id NUMBER;
    v_old    VARCHAR2(400);
    v_new    VARCHAR2(400);
BEGIN
    IF INSERTING THEN
        v_action := 'INSERT';
        v_rec_id := :NEW.booking_id;
        v_old    := NULL;
        v_new    := 'Member=' || :NEW.member_id ||
                    ';Class=' || :NEW.class_id ||
                    ';Status=' || :NEW.booking_status;
    ELSIF UPDATING THEN
        v_action := 'UPDATE';
        v_rec_id := :NEW.booking_id;
        v_old    := 'Status=' || :OLD.booking_status ||
                    ';Date=' || NVL(TO_CHAR(:OLD.booking_date, 'YYYY-MM-DD'), 'NULL');
        v_new    := 'Status=' || :NEW.booking_status ||
                    ';Date=' || NVL(TO_CHAR(:NEW.booking_date, 'YYYY-MM-DD'), 'NULL');
    ELSE
        v_action := 'DELETE';
        v_rec_id := :OLD.booking_id;
        v_old    := 'Member=' || :OLD.member_id ||
                    ';Class=' || :OLD.class_id ||
                    ';Status=' || :OLD.booking_status;
        v_new    := NULL;
    END IF;

    INSERT INTO gp_audit_log (
        audit_id, actor_user, actor_role, table_name, record_id,
        action_type, old_value, new_value, event_time
    ) VALUES (
        gp_audit_seq.NEXTVAL, USER, 'DB_TRIGGER', 'GP_CLASS_BOOKINGS', v_rec_id,
        v_action, v_old, v_new, SYSTIMESTAMP
    );
END;
/

-- 3. Analytical Report A: Member Status, Sauna & Weekly Visit Breakdown
SELECT member_status,
       uses_sauna,
       COUNT(*) AS member_count,
       ROUND(AVG(visit_per_week), 2) AS avg_visits_per_wk,
       ROUND(AVG(avg_time_in_gym), 1) AS avg_mins_in_gym
FROM gp_members
GROUP BY member_status, uses_sauna
ORDER BY member_count DESC;

-- 4. Analytical Report B: Generated Recommendations by Suggested Focus
SELECT suggested_focus,
       COUNT(*) AS plan_count,
       COUNT(DISTINCT member_id) AS unique_members
FROM gp_workout_recommendations
GROUP BY suggested_focus
ORDER BY plan_count DESC;

-- 5. Analytical Report C: Audit Log Summary by Table & Action
SELECT table_name,
       actor_role,
       action_type,
       COUNT(*) AS event_count
FROM gp_audit_log
GROUP BY table_name, actor_role, action_type
ORDER BY table_name, action_type;


