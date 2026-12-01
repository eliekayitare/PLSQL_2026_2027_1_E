-- =========================================================
-- AUCA - Database Development with PL/SQL
-- Assignment 6: Guarding the Registrar Data - Triggers
-- Phase 3: Audit, cascade and statement-level triggers
-- Author: Jarwin Worquie Monboe | ID: 26233
-- =========================================================

SET SERVEROUTPUT ON;

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Purpose : Write one ENROLLMENT_AUDIT row per changed enrollment
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Jarwin Worquie Monboe | ID: 26233
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
    v_action CHAR(1);
BEGIN
    IF INSERTING THEN
        v_action := 'I';
    ELSIF UPDATING THEN
        v_action := 'U';
    ELSE
        v_action := 'D';
    END IF;

    -- On INSERT :OLD is all NULL, on DELETE :NEW is all NULL
    INSERT INTO enrollment_audit (
        audit_id, enrollment_id, student_id, course_id, action,
        old_status, new_status, old_score, new_score, old_grade, new_grade
    )
    VALUES (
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
-- Purpose : Drop a student's Active enrollments when the student stops being Active
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN clause)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Jarwin Worquie Monboe | ID: 26233
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
-- A WHEN clause cannot use package constants, so 'Active' is typed here
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
    UPDATE enrollments
    SET    status = trg_support_pkg.c_status_dropped
    WHERE  student_id = :NEW.student_id
    AND    status = reg_constants_pkg.c_status_active;

    DBMS_OUTPUT.PUT_LINE('Cascade: ' || SQL%ROWCOUNT ||
        ' enrollment(s) of student ' || :NEW.student_id || ' set to Dropped');
END trg_students_status_cascade;
/

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Purpose : After the statement, no course may have more Active enrollments than max_students
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Jarwin Worquie Monboe | ID: 26233
-- ===========================================
-- Statement level: the table is not mutating any more once the statement has
-- finished, so one GROUP BY / HAVING query over ENROLLMENTS is allowed here.
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
BEGIN
    FOR r IN (
        SELECT c.course_code, c.max_students, COUNT(*) AS taken
        FROM   courses c
        JOIN   enrollments e ON e.course_id = c.course_id
        WHERE  e.status = reg_constants_pkg.c_status_active
        GROUP BY c.course_code, c.max_students
        HAVING COUNT(*) > c.max_students
    )
    LOOP
        -- raising here undoes the whole INSERT/UPDATE statement
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            r.course_code || ' has ' || r.taken || ' of ' || r.max_students || ' seats taken');
    END LOOP;
END trg_enrollments_capacity;
/

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Purpose : Block all changes to ENROLLMENTS while maintenance mode is on
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Jarwin Worquie Monboe | ID: 26233
-- ===========================================
-- Statement level is right because the rule does not depend on any row: the
-- flag is checked once, before anything is touched, and it also blocks
-- statements that would affect zero rows. A row-level trigger would repeat
-- the same check for every row.
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode);
    END IF;
END trg_enrollments_maintenance;
/

SHOW ERRORS
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
ORDER BY table_name, trigger_name;
