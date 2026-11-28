-- ===========================================
-- INSY 8311 - Assignment 6 : Guarding the Registrar Data - Triggers
-- File   : 04_audit_cascade_triggers.sql  (Phase 3)
-- Author : Kavumbagu Nicolas | ID: 28289
-- ===========================================

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================

SET SERVEROUTPUT ON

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

    INSERT INTO enrollment_audit
        (audit_id, enrollment_id, student_id, course_id, action,
         old_status, new_status, old_score, new_score, old_grade, new_grade)
    VALUES
        (enrollment_audit_seq.NEXTVAL,
         NVL(:NEW.enrollment_id, :OLD.enrollment_id),
         NVL(:NEW.student_id,    :OLD.student_id),
         NVL(:NEW.course_id,     :OLD.course_id),
         v_action,
         :OLD.status, :NEW.status,
         :OLD.score,  :NEW.score,
         :OLD.grade,  :NEW.grade);
END trg_enrollments_audit;
/

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
    UPDATE enrollments
    SET    status = 'Dropped'
    WHERE  student_id = :NEW.student_id
    AND    status = 'Active';

    DBMS_OUTPUT.PUT_LINE('Student ' || :NEW.student_id || ': ' || SQL%ROWCOUNT ||
                         ' Active enrollment(s) set to Dropped');
END trg_students_status_cascade;
/

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
BEGIN
    -- runs once the whole statement is finished, so the table is no longer mutating
    FOR r IN (SELECT c.course_code, c.max_students, COUNT(*) AS active_count
              FROM   enrollments e
              JOIN   courses c ON c.course_id = e.course_id
              WHERE  e.status = 'Active'
              GROUP  BY c.course_code, c.max_students
              HAVING COUNT(*) > c.max_students) LOOP
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                    r.course_code || ' has ' || r.active_count || ' of ' ||
                                    r.max_students || ' seats taken');
    END LOOP;
END trg_enrollments_capacity;
/

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
-- Why statement level: maintenance mode is a yes/no state of the whole table, it does not
-- depend on any row. A statement-level trigger runs once, before the first row is touched,
-- and it also runs when the statement affects 0 rows, so the check is done once and cannot
-- be skipped.
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode,
                                    'ENROLLMENTS is read-only for now');
    END IF;
END trg_enrollments_maintenance;
/

-- ---------- README question 1: the capacity check tried in a row-level trigger ----------

-- ===========================================
-- TRIGGER : trg_cap_experiment (temporary, dropped below)
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R4 (experiment for README question 1)
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
CREATE OR REPLACE TRIGGER trg_cap_experiment
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_count NUMBER;
    v_max   courses.max_students%TYPE;
BEGIN
    SELECT COUNT(*) INTO v_count
    FROM   enrollments
    WHERE  course_id = :NEW.course_id
    AND    status = 'Active';

    SELECT max_students INTO v_max
    FROM   courses
    WHERE  course_id = :NEW.course_id;

    IF v_count + 1 > v_max THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'course ' || :NEW.course_id);
    END IF;
END trg_cap_experiment;
/

BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    SELECT 9000 + ROWNUM, student_id, (SELECT MIN(course_id) FROM courses)
    FROM   students
    WHERE  ROWNUM <= 3;
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
        DBMS_OUTPUT.PUT_LINE(SQLERRM);
END;
/

DROP TRIGGER trg_cap_experiment;
