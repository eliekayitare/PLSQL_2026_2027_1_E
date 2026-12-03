-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Purpose : write one audit row for every insert, update or delete
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Munyemana Umuhoza Delice Christella | ID: 28208
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
    v_action        CHAR(1);
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_student_id    enrollments.student_id%TYPE;
    v_course_id     enrollments.course_id%TYPE;
BEGIN
    -- The predicates tell me which operation fired the trigger
    IF INSERTING THEN
        v_action := 'I';
    ELSIF UPDATING THEN
        v_action := 'U';
    ELSE
        v_action := 'D';
    END IF;

    -- On a DELETE the :NEW values are NULL, so I take the :OLD ones
    v_enrollment_id := NVL(:NEW.enrollment_id, :OLD.enrollment_id);
    v_student_id    := NVL(:NEW.student_id, :OLD.student_id);
    v_course_id     := NVL(:NEW.course_id, :OLD.course_id);

    -- changed_by and changed_at are filled by their default values
    INSERT INTO enrollment_audit (audit_id, enrollment_id, student_id, course_id, action, old_status, new_status, old_score, new_score, old_grade, new_grade)
    VALUES (enrollment_audit_seq.NEXTVAL, v_enrollment_id, v_student_id, v_course_id, v_action, :OLD.status, :NEW.status, :OLD.score, :NEW.score, :OLD.grade, :NEW.grade);
END trg_enrollments_audit;
/
SHOW ERRORS TRIGGER trg_enrollments_audit

-- ===========================================================================
-- TRIGGER : trg_students_status_cascade
-- Purpose : drop the Active enrollments of a student who is no longer Active
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Munyemana Umuhoza Delice Christella | ID: 28208
-- ==========================================================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
    
    UPDATE enrollments
    SET    status = 'Dropped'
    WHERE  student_id = :OLD.student_id
    AND    status     = 'Active';

    DBMS_OUTPUT.PUT_LINE('Student ' || :OLD.student_id || ': '
                         || SQL%ROWCOUNT || ' enrollment(s) set to Dropped');
END trg_students_status_cascade;
/
SHOW ERRORS TRIGGER trg_students_status_cascade

-- ===========================================================================
-- TRIGGER : trg_enrollments_capacity
-- Purpose : a course can never have more Active enrollments than max_students
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Munyemana Umuhoza Delice Christella | ID: 28208
-- =============================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
    c_active CONSTANT VARCHAR2(20) := 'Active';
BEGIN
    
    FOR r IN (SELECT c.course_code, c.max_students, COUNT(*) AS taken
              FROM   enrollments e
              JOIN   courses c ON c.course_id = e.course_id
              WHERE  e.status = c_active
              GROUP BY c.course_code, c.max_students
              HAVING COUNT(*) > c.max_students) LOOP
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                    r.course_code || ' has ' || r.taken
                                    || ' of ' || r.max_students || ' seats taken');
    END LOOP;
END trg_enrollments_capacity;
/
SHOW ERRORS TRIGGER trg_enrollments_capacity

-- =========================================================================
-- TRIGGER : trg_enrollments_maintenance
-- Purpose : block every change on ENROLLMENTS while maintenance mode is ON
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Munyemana Umuhoza Delice Christella | ID: 28208
-- ==========================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode);
    END IF;
END trg_enrollments_maintenance;
/
SHOW ERRORS TRIGGER trg_enrollments_maintenance

-- =========================================================
-- Tests for Phase 3 
-- =========================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
DECLARE

    PROCEDURE run (p_label IN VARCHAR2, p_sql IN VARCHAR2) IS
    BEGIN
        EXECUTE IMMEDIATE p_sql;
        DBMS_OUTPUT.PUT_LINE(RPAD(p_label, 38) || 'OK');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(RPAD(p_label, 38)
                || SUBSTR(SQLERRM, 1, INSTR(SQLERRM || CHR(10), CHR(10)) - 1));
    END run;
BEGIN
   
    run('Setup student 99101',
        q'[INSERT INTO students (student_id, first_name, last_name, email)
           VALUES (99101, 'Ann', 'Test', 'ann.test@example.com')]');
    run('Setup student 99102',
        q'[INSERT INTO students (student_id, first_name, last_name, email)
           VALUES (99102, 'Bob', 'Test', 'bob.test@example.com')]');
    run('Setup course TST102 (1 seat)',
        q'[INSERT INTO courses (course_id, course_name, course_code, credits, max_students)
           VALUES (99902, 'Trigger test 2', 'TST102', 3, 1)]');

    DBMS_OUTPUT.PUT_LINE('--- R7 audit ---');
    run('A1 insert enrollment',
        q'[INSERT INTO enrollments (enrollment_id, student_id, course_id, score)
           VALUES (99101, 99101, 99902, 87.3)]');
    run('A2 update score to 95',
        q'[UPDATE enrollments SET score = 95 WHERE enrollment_id = 99101]');
    run('A3 delete enrollment',
        q'[DELETE FROM enrollments WHERE enrollment_id = 99101]');
    FOR r IN (SELECT action,
                     NVL(old_status, '-') AS os, NVL(new_status, '-') AS ns,
                     NVL(TO_CHAR(old_score), '-') AS osc, NVL(TO_CHAR(new_score), '-') AS nsc,
                     NVL(old_grade, '-') AS og, NVL(new_grade, '-') AS ng
              FROM   enrollment_audit
              WHERE  enrollment_id = 99101
              ORDER BY audit_id) LOOP
        DBMS_OUTPUT.PUT_LINE('   audit ' || r.action || ' | status ' || r.os || ' -> ' || r.ns
                             || ' | score ' || r.osc || ' -> ' || r.nsc
                             || ' | grade ' || r.og || ' -> ' || r.ng);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('--- R4 capacity ---');
    run('C1 first student takes the seat',
        q'[INSERT INTO enrollments (enrollment_id, student_id, course_id)
           VALUES (99102, 99101, 99902)]');
    run('C2 second student, course is full',
        q'[INSERT INTO enrollments (enrollment_id, student_id, course_id)
           VALUES (99103, 99102, 99902)]');
    run('C3 first student drops',
        q'[UPDATE enrollments SET status = 'Dropped' WHERE enrollment_id = 99102]');
    run('C4 second student now fits',
        q'[INSERT INTO enrollments (enrollment_id, student_id, course_id)
           VALUES (99103, 99102, 99902)]');
    run('C5 first student comes back (update)',
        q'[UPDATE enrollments SET status = 'Active' WHERE enrollment_id = 99102]');

    DBMS_OUTPUT.PUT_LINE('--- R8 cascade ---');
    run('D1 student 99102 Active -> Inactive',
        q'[UPDATE students SET status = 'Inactive' WHERE student_id = 99102]');
    FOR r IN (SELECT status FROM enrollments WHERE enrollment_id = 99103) LOOP
        DBMS_OUTPUT.PUT_LINE('   enrollment 99103 status is now: ' || r.status);
    END LOOP;
    run('D2 Inactive -> Suspended (no cascade)',
        q'[UPDATE students SET status = 'Suspended' WHERE student_id = 99102]');

    DBMS_OUTPUT.PUT_LINE('--- R10 maintenance mode ---');
    trg_support_pkg.set_maintenance_mode(TRUE);
    run('M1 insert while ON',
        q'[INSERT INTO enrollments (enrollment_id, student_id, course_id)
           VALUES (99104, 99101, 99902)]');
    run('M2 update while ON',
        q'[UPDATE enrollments SET status = 'Dropped' WHERE enrollment_id = 99102]');
    run('M3 delete while ON',
        q'[DELETE FROM enrollments WHERE enrollment_id = 99102]');
    run('M4 update that changes 0 rows',
        q'[UPDATE enrollments SET status = 'Dropped' WHERE 1 = 0]');
    trg_support_pkg.set_maintenance_mode(FALSE);
    run('M5 update after switching OFF',
        q'[UPDATE enrollments SET status = 'Dropped' WHERE enrollment_id = 99102]');

    
    ROLLBACK;
END;
/