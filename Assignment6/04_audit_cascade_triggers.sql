-- ===========================================
-- SCRIPT  : 04_audit_cascade_triggers.sql
-- Purpose : Phase 3 audit, cascade and statement-level triggers
-- Author  : SEBATWARE Bonny | ID: 28321
-- ===========================================
SET SERVEROUTPUT ON;
SET PAGESIZE 100;
SET LINESIZE 160;

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : SEBATWARE Bonny | ID: 28321
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
    v_action enrollment_audit.action%TYPE;
BEGIN
    v_action := CASE
                    WHEN INSERTING THEN 'I'
                    WHEN UPDATING  THEN 'U'
                    ELSE 'D'
                END;

    INSERT INTO enrollment_audit (
        audit_id, enrollment_id, student_id, course_id, action,
        old_status, new_status, old_score, new_score, old_grade, new_grade
    ) VALUES (
        enrollment_audit_seq.NEXTVAL,
        NVL(:NEW.enrollment_id, :OLD.enrollment_id),
        NVL(:NEW.student_id,    :OLD.student_id),
        NVL(:NEW.course_id,     :OLD.course_id),
        v_action,
        :OLD.status, :NEW.status,
        :OLD.score,  :NEW.score,
        :OLD.grade,  :NEW.grade
    );
END trg_enrollments_audit;
/

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : SEBATWARE Bonny | ID: 28321
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
    UPDATE enrollments
       SET status = 'Dropped'
     WHERE student_id = :NEW.student_id
       AND status     = reg_constants_pkg.c_status_active;

    DBMS_OUTPUT.PUT_LINE('Student ' || :NEW.student_id || ' is now ' || :NEW.status ||
                         ': ' || SQL%ROWCOUNT || ' Active enrollment(s) set to Dropped');
END trg_students_status_cascade;
/

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : SEBATWARE Bonny | ID: 28321
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
BEGIN
    FOR r IN (SELECT c.course_code,
                     c.max_students,
                     COUNT(*) AS active_count
                FROM enrollments e
                JOIN courses c
                  ON c.course_id = e.course_id
               WHERE e.status = reg_constants_pkg.c_status_active
               GROUP BY c.course_code, c.max_students
              HAVING COUNT(*) > c.max_students)
    LOOP
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
            r.course_code || ' has ' || r.active_count || ' Active enrollments for ' ||
            r.max_students || ' seats');
    END LOOP;
END trg_enrollments_capacity;
/

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : SEBATWARE Bonny | ID: 28321
-- ===========================================
-- Statement level is right for R10: maintenance mode does not depend on
-- any row, so the check runs once per statement (not once per row) and
-- rejects the whole statement before any row is touched, even when the
-- statement would affect no rows.
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode,
            'no INSERT, UPDATE or DELETE on ENROLLMENTS is allowed');
    END IF;
END trg_enrollments_maintenance;
/

SELECT trigger_name, table_name, trigger_type, triggering_event, status
  FROM user_triggers
 WHERE trigger_name IN ('TRG_ENROLLMENTS_AUDIT', 'TRG_STUDENTS_STATUS_CASCADE',
                        'TRG_ENROLLMENTS_CAPACITY', 'TRG_ENROLLMENTS_MAINTENANCE')
 ORDER BY table_name, trigger_name;

SELECT object_name, status
  FROM user_objects
 WHERE object_type = 'TRIGGER'
   AND object_name IN ('TRG_ENROLLMENTS_AUDIT', 'TRG_STUDENTS_STATUS_CASCADE',
                       'TRG_ENROLLMENTS_CAPACITY', 'TRG_ENROLLMENTS_MAINTENANCE')
 ORDER BY object_name;
