-- ============================================================================
-- SCRIPT  : 04_audit_cascade_triggers.sql
-- PURPOSE : Phase 3 - Audit, Cascade, and Statement-Level Triggers
-- AUTHOR  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ============================================================================

SET SERVEROUTPUT ON

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Purpose : records every INSERT, UPDATE, and DELETE on ENROLLMENTS into ENROLLMENT_AUDIT
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
    AFTER INSERT OR UPDATE OR DELETE ON enrollments
    FOR EACH ROW
DECLARE
    v_action        enrollment_audit.action%TYPE;
    v_enrollment_id enrollment_audit.enrollment_id%TYPE;
    v_student_id    enrollment_audit.student_id%TYPE;
    v_course_id     enrollment_audit.course_id%TYPE;
BEGIN
    IF INSERTING THEN
        v_action        := 'I';
        v_enrollment_id := :NEW.enrollment_id;
        v_student_id    := :NEW.student_id;
        v_course_id     := :NEW.course_id;
    ELSIF UPDATING THEN
        v_action        := 'U';
        v_enrollment_id := :NEW.enrollment_id;
        v_student_id    := :NEW.student_id;
        v_course_id     := :NEW.course_id;
    ELSIF DELETING THEN
        v_action        := 'D';
        v_enrollment_id := :OLD.enrollment_id;
        v_student_id    := :OLD.student_id;
        v_course_id     := :OLD.course_id;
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
        :OLD.status,
        :NEW.status,
        :OLD.score,
        :NEW.score,
        :OLD.grade,
        :NEW.grade,
        USER,
        SYSTIMESTAMP
    );
END trg_enrollments_audit;
/

SHOW ERRORS TRIGGER trg_enrollments_audit;

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Purpose : drops Active enrollments when a student leaves Active status
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
    AFTER UPDATE OF status ON students
    FOR EACH ROW
    WHEN (OLD.status = 'Active' AND NVL(NEW.status, 'X') <> 'Active')
BEGIN
    UPDATE enrollments
    SET    status = 'Dropped'
    WHERE  student_id = :NEW.student_id
    AND    status     = reg_constants_pkg.c_enrollment_active;

    DBMS_OUTPUT.PUT_LINE(
        'Student ' || :NEW.student_id || ' status changed from Active to ' ||
        :NEW.status || ': ' || SQL%ROWCOUNT || ' enrollment(s) set to Dropped.'
    );
END trg_students_status_cascade;
/

SHOW ERRORS TRIGGER trg_students_status_cascade;

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Purpose : enforces course max_students across the full statement after INSERT/UPDATE
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
    AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
    v_course_code  courses.course_code%TYPE;
    v_active_count NUMBER;
    v_max_students courses.max_students%TYPE;
BEGIN
    SELECT c.course_code,
           COUNT(e.enrollment_id),
           c.max_students
    INTO   v_course_code,
           v_active_count,
           v_max_students
    FROM   courses c
    JOIN   enrollments e ON e.course_id = c.course_id
    WHERE  e.status = reg_constants_pkg.c_enrollment_active
    GROUP BY c.course_id, c.course_code, c.max_students
    HAVING COUNT(e.enrollment_id) > c.max_students
    FETCH FIRST 1 ROW ONLY;

    trg_support_pkg.raise_error(
        trg_support_pkg.c_err_course_full,
        v_course_code || ' has ' || v_active_count ||
        ' of ' || v_max_students || ' seats taken'
    );
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        NULL;
END trg_enrollments_capacity;
/

SHOW ERRORS TRIGGER trg_enrollments_capacity;

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Purpose : blocks all DML on ENROLLMENTS while Registrar maintenance mode is ON
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
/*
 * Why a BEFORE STATEMENT trigger is the right level for Rule R10:
 * Maintenance mode is a table-wide operational lock stored in trg_support_pkg;
 * it does not depend on any individual row's :OLD or :NEW column values.
 * Checking trg_support_pkg.is_maintenance_mode once at BEFORE STATEMENT level:
 *   1. Stops the statement immediately before any row-level validation, cascade,
 *      or audit trigger runs, avoiding wasted per-row work.
 *   2. Enforces the maintenance lock consistently even if a DML statement
 *      matches zero rows (where a FOR EACH ROW trigger would not fire at all).
 */
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
    BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'ENROLLMENTS changes are blocked while maintenance mode is active'
        );
    END IF;
END trg_enrollments_maintenance;
/

SHOW ERRORS TRIGGER trg_enrollments_maintenance;

-- Verification: Confirm all 8 triggers (Phases 2 and 3) are compiled and ENABLED
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
WHERE  trigger_name LIKE 'TRG\_%' ESCAPE '\'
AND    table_name IN ('STUDENTS', 'COURSES', 'ENROLLMENTS')
ORDER BY table_name, trigger_name;
