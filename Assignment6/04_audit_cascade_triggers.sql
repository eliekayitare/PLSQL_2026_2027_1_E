-- ============================================================================
-- File: 04_audit_cascade_triggers.sql
-- Phase 3: Audit, Cascade, and Statement-Level Triggers (INSY 8311 - Assignment 6)
-- Author: ONDO ABESSOLO Diamant Anthony | ID: 26237
-- ============================================================================

-- ============================================================================
-- TRIGGER: trg_enrollments_audit
-- Table  : ENROLLMENTS
-- Timing : AFTER   Level: ROW
-- Events : INSERT OR UPDATE OR DELETE
-- Rules  : R7
-- Author : ONDO ABESSOLO Diamant Anthony   ID: 26237
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
    AFTER INSERT OR UPDATE OR DELETE ON enrollments
    FOR EACH ROW
DECLARE
    v_action        CHAR(1);
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_student_id    enrollments.student_id%TYPE;
    v_course_id     enrollments.course_id%TYPE;
    v_old_status    enrollments.status%TYPE;
    v_new_status    enrollments.status%TYPE;
    v_old_score     enrollments.score%TYPE;
    v_new_score     enrollments.score%TYPE;
    v_old_grade     enrollments.grade%TYPE;
    v_new_grade     enrollments.grade%TYPE;
BEGIN
    IF INSERTING THEN
        v_action        := 'I';
        v_enrollment_id := :NEW.enrollment_id;
        v_student_id    := :NEW.student_id;
        v_course_id     := :NEW.course_id;
        v_old_status    := NULL;
        v_new_status    := :NEW.status;
        v_old_score     := NULL;
        v_new_score     := :NEW.score;
        v_old_grade     := NULL;
        v_new_grade     := :NEW.grade;
    ELSIF UPDATING THEN
        v_action        := 'U';
        v_enrollment_id := :NEW.enrollment_id;
        v_student_id    := :NEW.student_id;
        v_course_id     := :NEW.course_id;
        v_old_status    := :OLD.status;
        v_new_status    := :NEW.status;
        v_old_score     := :OLD.score;
        v_new_score     := :NEW.score;
        v_old_grade     := :OLD.grade;
        v_new_grade     := :NEW.grade;
    ELSIF DELETING THEN
        v_action        := 'D';
        v_enrollment_id := :OLD.enrollment_id;
        v_student_id    := :OLD.student_id;
        v_course_id     := :OLD.course_id;
        v_old_status    := :OLD.status;
        v_new_status    := NULL;
        v_old_score     := :OLD.score;
        v_new_score     := NULL;
        v_old_grade     := :OLD.grade;
        v_new_grade     := NULL;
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
        v_enrollment_id,
        v_student_id,
        v_course_id,
        v_action,
        v_old_status,
        v_new_status,
        v_old_score,
        v_new_score,
        v_old_grade,
        v_new_grade,
        USER,
        SYSTIMESTAMP
    );
END trg_enrollments_audit;
/

-- ============================================================================
-- TRIGGER: trg_students_status_cascade
-- Table  : STUDENTS
-- Timing : AFTER   Level: ROW (with WHEN clause)
-- Events : UPDATE OF status
-- Rules  : R8
-- Author : ONDO ABESSOLO Diamant Anthony   ID: 26237
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
    AFTER UPDATE OF status ON students
    FOR EACH ROW
    WHEN (OLD.status = 'Active' AND NVL(NEW.status, '~') <> 'Active')
BEGIN
    UPDATE enrollments
       SET status = 'Dropped'
     WHERE student_id = :NEW.student_id
       AND status = 'Active';

    DBMS_OUTPUT.PUT_LINE(
        'trg_students_status_cascade: set ' || SQL%ROWCOUNT ||
        ' active enrollment(s) to Dropped for student ' || :NEW.student_id
    );
END trg_students_status_cascade;
/

-- ============================================================================
-- TRIGGER: trg_enrollments_capacity
-- Table  : ENROLLMENTS
-- Timing : AFTER   Level: STATEMENT
-- Events : INSERT OR UPDATE OF status
-- Rules  : R4
-- Author : ONDO ABESSOLO Diamant Anthony   ID: 26237
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
    AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
    v_course_code courses.course_code%TYPE;
    v_max_stu     courses.max_students%TYPE;
    v_active_cnt  NUMBER;
BEGIN
    SELECT course_code,
           max_students,
           active_cnt
      INTO v_course_code,
           v_max_stu,
           v_active_cnt
      FROM (
          SELECT c.course_code,
                 c.max_students,
                 COUNT(e.enrollment_id) AS active_cnt
            FROM courses c
            JOIN enrollments e
              ON c.course_id = e.course_id
             AND e.status = 'Active'
           GROUP BY c.course_id,
                    c.course_code,
                    c.max_students
          HAVING COUNT(e.enrollment_id) > NVL(c.max_students, 0)
           ORDER BY c.course_code
      )
     WHERE ROWNUM = 1;

    trg_support_pkg.raise_error(
        trg_support_pkg.c_err_course_full,
        v_course_code || ' has ' || v_active_cnt ||
        ' of ' || NVL(TO_CHAR(v_max_stu), '0') || ' active seats taken'
    );
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        NULL;
END trg_enrollments_capacity;
/

-- ============================================================================
-- TRIGGER: trg_enrollments_maintenance
-- Table  : ENROLLMENTS
-- Timing : BEFORE   Level: STATEMENT
-- Events : INSERT OR UPDATE OR DELETE
-- Rules  : R10
-- Author : ONDO ABESSOLO Diamant Anthony   ID: 26237
--
-- Why STATEMENT level: Maintenance mode applies once to the whole DML
-- statement rather than row by row. Checking it once before the statement
-- starts rejects blocked statements right away without running row-level
-- validation or touching rows unnecessarily.
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
    BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'DML on ENROLLMENTS is blocked while maintenance mode is active'
        );
    END IF;
END trg_enrollments_maintenance;
/