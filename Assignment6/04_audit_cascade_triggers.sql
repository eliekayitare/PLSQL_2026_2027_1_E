-- ===========================================
-- SCRIPT  : 04_audit_cascade_triggers.sql
-- Phase   : 3 - Audit, cascade and statement-level triggers
-- Purpose : README question 1 demo (mutating table), then
--           trg_enrollments_audit, trg_students_status_cascade,
--           trg_enrollments_capacity, trg_enrollments_maintenance
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================

SET SERVEROUTPUT ON SIZE UNLIMITED

PROMPT ===== README question 1: capacity check in a BEFORE INSERT row trigger =====

-- ===========================================
-- TRIGGER : trg_enrollments_capacity_demo (temporary, dropped below)
-- Purpose : first try of R4 at row level, to show ORA-04091
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R4 (wrong place - demo only)
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity_demo
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_active PLS_INTEGER;
    v_max    courses.max_students%TYPE;
BEGIN
    SELECT COUNT(*)
    INTO   v_active
    FROM   enrollments
    WHERE  course_id = :NEW.course_id
    AND    status    = reg_constants_pkg.c_enrollment_active;

    SELECT max_students INTO v_max FROM courses WHERE course_id = :NEW.course_id;

    IF v_active >= v_max THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                    'course ' || :NEW.course_id);
    END IF;
END trg_enrollments_capacity_demo;
/

BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    SELECT NVL(MAX(enrollment_id), 0) + 1, 1010, 103
    FROM   enrollments;
    DBMS_OUTPUT.PUT_LINE('INSERT ... SELECT worked (not expected)');
    ROLLBACK;
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('INSERT ... SELECT failed as expected:');
        DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
        DBMS_OUTPUT.PUT_LINE('SQLERRM = ' || SQLERRM);
END;
/

DROP TRIGGER trg_enrollments_capacity_demo;

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Purpose : write one ENROLLMENT_AUDIT row for every inserted,
--           updated or deleted enrollment, with old and new values
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
    v_action enrollment_audit.action%TYPE;
BEGIN
    IF INSERTING THEN
        v_action := trg_support_pkg.c_action_insert;
    ELSIF UPDATING THEN
        v_action := trg_support_pkg.c_action_update;
    ELSE
        v_action := trg_support_pkg.c_action_delete;
    END IF;

    INSERT INTO enrollment_audit (audit_id, enrollment_id, student_id, course_id, action,
                                  old_status, new_status, old_score, new_score,
                                  old_grade, new_grade)
    VALUES (enrollment_audit_seq.NEXTVAL,
            NVL(:NEW.enrollment_id, :OLD.enrollment_id),
            NVL(:NEW.student_id,    :OLD.student_id),
            NVL(:NEW.course_id,     :OLD.course_id),
            v_action,
            :OLD.status, :NEW.status,
            :OLD.score,  :NEW.score,
            :OLD.grade,  :NEW.grade);
END trg_enrollments_audit;
/
SHOW ERRORS TRIGGER trg_enrollments_audit

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Purpose : when a student stops being Active, set all his or her
--           Active enrollments to Dropped
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW, with WHEN
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================
-- The WHEN clause cannot use package constants, so the value
-- 'Active' (reg_constants_pkg.c_student_active) is written here.
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND (NEW.status IS NULL OR NEW.status <> 'Active'))
BEGIN
    UPDATE enrollments
    SET    status     = trg_support_pkg.c_status_dropped
    WHERE  student_id = :NEW.student_id
    AND    status     = reg_constants_pkg.c_enrollment_active;

    DBMS_OUTPUT.PUT_LINE('Student ' || :NEW.student_id || ' is now ' || :NEW.status || ': '
                         || SQL%ROWCOUNT || ' enrollment(s) set to '
                         || trg_support_pkg.c_status_dropped);
END trg_students_status_cascade;
/
SHOW ERRORS TRIGGER trg_students_status_cascade

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Purpose : after the whole statement, make sure no course has more
--           Active enrollments than max_students
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
    CURSOR c_full IS
        SELECT c.course_code, c.max_students, COUNT(*) AS active_count
        FROM   courses c
        JOIN   enrollments e ON e.course_id = c.course_id
        WHERE  e.status = reg_constants_pkg.c_enrollment_active
        GROUP BY c.course_id, c.course_code, c.max_students
        HAVING COUNT(*) > c.max_students;

    r_full c_full%ROWTYPE;
BEGIN
    OPEN c_full;
    FETCH c_full INTO r_full;

    IF c_full%FOUND THEN
        CLOSE c_full;
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                    r_full.course_code || ' would have ' || r_full.active_count
                                    || ' Active enrollments for ' || r_full.max_students || ' seats');
    END IF;

    CLOSE c_full;
END trg_enrollments_capacity;
/
SHOW ERRORS TRIGGER trg_enrollments_capacity

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Purpose : block every change to ENROLLMENTS while maintenance
--           mode is on
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================
-- Why statement level: the rule is about the whole statement, not
-- about one row. A BEFORE statement trigger runs once, before any row
-- is touched, so the statement is stopped at once (even when it would
-- change 0 rows or thousands of rows), and the check is not repeated
-- for every row. It does not look at :NEW or :OLD at all.
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode,
                                    'ENROLLMENTS cannot be changed now');
    END IF;
END trg_enrollments_maintenance;
/
SHOW ERRORS TRIGGER trg_enrollments_maintenance

COLUMN trigger_name     FORMAT A32
COLUMN table_name       FORMAT A12
COLUMN trigger_type     FORMAT A16
COLUMN triggering_event FORMAT A28
COLUMN status           FORMAT A9

SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
ORDER BY table_name, trigger_name;