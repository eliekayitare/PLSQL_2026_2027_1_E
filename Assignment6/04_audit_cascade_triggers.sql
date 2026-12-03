-- ============================================================================
-- SCRIPT  : 04_after_and_statement_triggers.sql
-- PURPOSE : Phase 3 - Audit, Cascade, and Statement-Level Triggers
--           (trg_enrollments_audit, trg_students_status_cascade,
--            trg_enrollments_capacity, trg_enrollments_maintenance)
-- AUTHOR  : Senga Samuel Beni | ID: 24002
-- ============================================================================

SET SERVEROUTPUT ON;

-- ----------------------------------------------------------------------------
-- 3.1 trg_enrollments_audit (AFTER INSERT OR UPDATE OR DELETE - Rule R7)
-- ----------------------------------------------------------------------------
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
END;
/

-- ----------------------------------------------------------------------------
-- 3.2 trg_students_status_cascade (AFTER UPDATE OF status - Rule R8)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
    UPDATE enrollments
       SET status = 'Dropped'
     WHERE student_id = :NEW.student_id
       AND status = 'Active';

    DBMS_OUTPUT.PUT_LINE(
        'Cascade (R8): Student ' || :NEW.student_id ||
        ' changed from Active to ' || :NEW.status ||
        ' -> ' || SQL%ROWCOUNT || ' Active enrollment(s) set to Dropped.'
    );
END;
/

-- ----------------------------------------------------------------------------
-- 3.3 trg_enrollments_capacity (AFTER INSERT OR UPDATE OF status - Rule R4)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
    v_course_code courses.course_code%TYPE;
    v_active_cnt  NUMBER;
    v_max_stud    courses.max_students%TYPE;
BEGIN
    SELECT c.course_code,
           COUNT(e.enrollment_id),
           c.max_students
      INTO v_course_code,
           v_active_cnt,
           v_max_stud
      FROM courses c
      JOIN enrollments e ON c.course_id = e.course_id
     WHERE e.status = 'Active'
     GROUP BY c.course_id, c.course_code, c.max_students
    HAVING COUNT(e.enrollment_id) > c.max_students
     FETCH FIRST 1 ROWS ONLY;

    -- If a row is returned, at least one course exceeds max_students -> rollback statement
    trg_support_pkg.raise_error(
        trg_support_pkg.c_err_course_full,
        v_course_code || ' has ' || v_active_cnt || ' of ' || v_max_stud || ' seats taken'
    );
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        NULL; -- All courses are within capacity
END;
/

-- ----------------------------------------------------------------------------
-- 3.4 trg_enrollments_maintenance (BEFORE INSERT OR UPDATE OR DELETE - Rule R10)
-- ----------------------------------------------------------------------------
-- WHY STATEMENT-LEVEL IS THE RIGHT LEVEL FOR RULE R10:
-- 1. Maintenance mode is a system-wide session condition, not a row-dependent rule:
--    checking it once per DML statement avoids redundant function calls on every row.
-- 2. Even if a multi-row UPDATE or DELETE matches 0 rows (e.g. WHERE 1 = 0),
--    a statement-level BEFORE trigger still fires and enforces the maintenance lock
--    immediately before any row processing or table scan occurs.
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'Disable maintenance mode via trg_support_pkg.set_maintenance_mode(FALSE) first'
        );
    END IF;
END;
/

SHOW ERRORS TRIGGER trg_enrollments_audit;
SHOW ERRORS TRIGGER trg_students_status_cascade;
SHOW ERRORS TRIGGER trg_enrollments_capacity;
SHOW ERRORS TRIGGER trg_enrollments_maintenance;

-- Verify all 4 Phase 3 triggers are ENABLED and VALID
SELECT trigger_name, table_name, trigger_type, triggering_event, status
  FROM user_triggers
 WHERE trigger_name IN (
     'TRG_ENROLLMENTS_AUDIT',
     'TRG_STUDENTS_STATUS_CASCADE',
     'TRG_ENROLLMENTS_CAPACITY',
     'TRG_ENROLLMENTS_MAINTENANCE'
 )
 ORDER BY trigger_name;