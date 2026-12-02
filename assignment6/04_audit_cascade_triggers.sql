-- ============================================================================
-- File:   04_audit_cascade_triggers.sql
-- Phase:  Phase 3 - Audit, Cascade and Statement-Level Triggers
-- Course: INSY 8311 - Database Development with PL/SQL
-- Author: BYIRINGIRO FRED ID: 20251IMA024
-- ============================================================================

-- ============================================================================
-- TRIGGER: trg_enrollments_audit
-- Table  : ENROLLMENTS
-- Timing : AFTER  Level: ROW
-- Events : INSERT OR UPDATE OR DELETE
-- Rules  : R7
-- Author : BYIRINGIRO FRED ID: 20251IMA024
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
    v_action CHAR(1);
BEGIN
    IF INSERTING THEN
        v_action := 'I';
        INSERT INTO enrollment_audit (
            audit_id, enrollment_id, student_id, course_id, action,
            old_status, new_status, old_score, new_score, old_grade, new_grade
        ) VALUES (
            enrollment_audit_seq.NEXTVAL,
            :NEW.enrollment_id,
            :NEW.student_id,
            :NEW.course_id,
            v_action,
            NULL,
            :NEW.status,
            NULL,
            :NEW.score,
            NULL,
            :NEW.grade
        );

    ELSIF UPDATING THEN
        v_action := 'U';
        INSERT INTO enrollment_audit (
            audit_id, enrollment_id, student_id, course_id, action,
            old_status, new_status, old_score, new_score, old_grade, new_grade
        ) VALUES (
            enrollment_audit_seq.NEXTVAL,
            :NEW.enrollment_id,
            :NEW.student_id,
            :NEW.course_id,
            v_action,
            :OLD.status,
            :NEW.status,
            :OLD.score,
            :NEW.score,
            :OLD.grade,
            :NEW.grade
        );

    ELSIF DELETING THEN
        v_action := 'D';
        INSERT INTO enrollment_audit (
            audit_id, enrollment_id, student_id, course_id, action,
            old_status, new_status, old_score, new_score, old_grade, new_grade
        ) VALUES (
            enrollment_audit_seq.NEXTVAL,
            :OLD.enrollment_id,
            :OLD.student_id,
            :OLD.course_id,
            v_action,
            :OLD.status,
            NULL,
            :OLD.score,
            NULL,
            :OLD.grade,
            NULL
        );
    END IF;
END trg_enrollments_audit;
/

-- ============================================================================
-- TRIGGER: trg_students_status_cascade
-- Table  : STUDENTS
-- Timing : AFTER  Level: ROW (with WHEN clause)
-- Events : UPDATE OF status
-- Rules  : R8
-- Author : BYIRINGIRO FRED ID: 20251IMA024
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
DECLARE
    v_dropped_count PLS_INTEGER;
BEGIN
    UPDATE enrollments
       SET status = 'Dropped'
     WHERE student_id = :NEW.student_id
       AND status = 'Active';

    v_dropped_count := SQL%ROWCOUNT;

    DBMS_OUTPUT.PUT_LINE(
        'Cascade R8: Student ' || :NEW.student_id || ' changed from Active to ' ||
        :NEW.status || ' -> ' || v_dropped_count || ' Active enrollment(s) set to Dropped.'
    );
END trg_students_status_cascade;
/

-- ============================================================================
-- TRIGGER: trg_enrollments_capacity
-- Table  : ENROLLMENTS
-- Timing : AFTER  Level: STATEMENT
-- Events : INSERT OR UPDATE OF status
-- Rules  : R4
-- Author : BYIRINGIRO FRED ID: 20251IMA024
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
    v_course_code  courses.course_code%TYPE;
    v_active_count PLS_INTEGER;
    v_max_students courses.max_students%TYPE;
BEGIN
    -- Check across the whole table after all row-level changes have completed
    SELECT c.course_code, COUNT(e.enrollment_id), c.max_students
      INTO v_course_code, v_active_count, v_max_students
      FROM courses c
      JOIN enrollments e ON c.course_id = e.course_id
     WHERE e.status = 'Active'
     GROUP BY c.course_id, c.course_code, c.max_students
    HAVING COUNT(e.enrollment_id) > c.max_students
     FETCH FIRST 1 ROW ONLY;

    -- If a violating course is found, raise -20103 to roll back the entire statement
    trg_support_pkg.raise_error(
        trg_support_pkg.c_err_course_full,
        v_course_code || ' has ' || v_active_count || ' of ' || v_max_students || ' seats taken'
    );
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        -- No course exceeds its max_students limit
        NULL;
END trg_enrollments_capacity;
/

-- ============================================================================
-- TRIGGER: trg_enrollments_maintenance
-- Table  : ENROLLMENTS
-- Timing : BEFORE  Level: STATEMENT
-- Events : INSERT OR UPDATE OR DELETE
-- Rules  : R10
-- Author : BYIRINGIRO FRED | ID: 20251IMA024
--
-- Design note(Phase 3.4) :
-- A statement-level BEFORE trigger is the best choice for maintenance mode.
-- Maintenance mode applies to the whole system, not just individual rows
-- Checking the maintenance status once before a command runs gives three main benefits:
--   1. Avoids redundant per-row function calls during multi-row DML.
--   2. It blocks the command right away before the database does any extra checks, updates, or logging on individual rows.
--   3. Blocks 1. all change commands during maintenance mode, even if a command affects zero rows.
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'Changes to ENROLLMENTS are blocked while maintenance mode is ON'
        );
    END IF;
END trg_enrollments_maintenance;
/