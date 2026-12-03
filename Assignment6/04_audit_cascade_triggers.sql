SET SERVEROUTPUT ON;
SET DEFINE OFF;

-- ============================================================================
-- TRIGGER : trg_enrollments_audit
-- Purpose : Records INSERT, UPDATE, and DELETE changes on ENROLLMENTS
--           into ENROLLMENT_AUDIT with old/new values, user, and timestamp
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : RWANGABWOBA IGIRANEZA MARIE PAUL | ID: 28210
-- ============================================================================
-- 3.1. trg_enrollments_audit
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
    v_action CHAR(1);
    v_enr_id enrollments.enrollment_id%TYPE;
    v_stu_id enrollments.student_id%TYPE;
    v_crs_id enrollments.course_id%TYPE;
BEGIN
    IF INSERTING THEN
        v_action := 'I';
        v_enr_id := :NEW.enrollment_id;
        v_stu_id := :NEW.student_id;
        v_crs_id := :NEW.course_id;
    ELSIF UPDATING THEN
        v_action := 'U';
        v_enr_id := NVL(:NEW.enrollment_id, :OLD.enrollment_id);
        v_stu_id := NVL(:NEW.student_id, :OLD.student_id);
        v_crs_id := NVL(:NEW.course_id, :OLD.course_id);
    ELSE
        v_action := 'D';
        v_enr_id := :OLD.enrollment_id;
        v_stu_id := :OLD.student_id;
        v_crs_id := :OLD.course_id;
    END IF;

    INSERT INTO enrollment_audit (
        audit_id,
        enrollment_id,
        student_id,
        course_id,
        action,
        old_status,
        new_status,
        old_score,
        new_score,
        old_grade,
        new_grade,
        changed_by,
        changed_at
    ) VALUES (
        enrollment_audit_seq.NEXTVAL,
        v_enr_id,
        v_stu_id,
        v_crs_id,
        v_action,
        :OLD.status,
        :NEW.status,
        :OLD.score,
        :NEW.score,
        :OLD.grade,
        :NEW.grade,
        USER,
        SYSTIMESTAMP
    );
END;
/

-- ============================================================================
-- TRIGGER : trg_students_status_cascade
-- Purpose : Drops Active enrollments when a student leaves Active status
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN clause)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : RWANGABWOBA IGIRANEZA MARIE PAUL | ID: 28210
-- ============================================================================
-- 3.2. trg_students_status_cascade
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NVL(NEW.status, '##') <> 'Active')
BEGIN
    UPDATE enrollments
    SET status = 'Dropped'
    WHERE student_id = :NEW.student_id
      AND status = 'Active';

    DBMS_OUTPUT.PUT_LINE(
        'Cascade R8 -> Student ' || :NEW.student_id ||
        ' left Active (' || :NEW.status || '); dropped ' ||
        SQL%ROWCOUNT || ' Active enrollment(s).'
    );
END;
/

-- ============================================================================
-- TRIGGER : trg_enrollments_capacity
-- Purpose : Ensures no course exceeds max_students Active enrollments after
--           a statement completes (-20103)
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : RWANGABWOBA IGIRANEZA MARIE PAUL | ID: 28210
-- ============================================================================
-- 3.3. trg_enrollments_capacity
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
    CURSOR c_over_cap IS
        SELECT
            c.course_code,
            c.max_students,
            COUNT(e.enrollment_id) AS active_cnt
        FROM courses c
        JOIN enrollments e
          ON e.course_id = c.course_id
        WHERE e.status = 'Active'
        GROUP BY
            c.course_id,
            c.course_code,
            c.max_students
        HAVING COUNT(e.enrollment_id) > c.max_students;
BEGIN
    FOR r_course IN c_over_cap LOOP
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            r_course.course_code || ' has ' || r_course.active_cnt ||
            ' of ' || r_course.max_students || ' Active seats taken'
        );
    END LOOP;
END;
/

-- ============================================================================
-- TRIGGER : trg_enrollments_maintenance
-- Purpose : Blocks ENROLLMENTS DML statements when maintenance mode is ON
--           (-20108) before row processing begins
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : RWANGABWOBA IGIRANEZA MARIE PAUL | ID: 28210
-- ============================================================================
-- 3.4. trg_enrollments_maintenance
-- Statement-level timing fits rule R10 because maintenance mode applies to
-- the whole DML statement before row changes or row-level triggers execute,
-- blocking disallowed statements upfront once per statement.
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'ENROLLMENTS is currently in maintenance mode'
        );
    END IF;
END;
/