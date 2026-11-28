
-- ============================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA - TRIGGERS
-- Course: INSY 8311 - Database Development with PL/SQL
-- Phase 3: Audit, Cascade and Statement-Level Triggers
-- Author: MANZI KEVIN | ID: 28242
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- 3.1 ENROLLMENT AUDIT TRIGGER
-- Trigger : TRG_ENROLLMENTS_AUDIT
-- Table   : ENROLLMENTS
-- Timing  : AFTER
-- Level   : ROW
-- Events  : INSERT, UPDATE, DELETE
-- Rules   : R7
-- Purpose : Record every enrollment change in the audit table.
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
BEGIN

    IF INSERTING THEN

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
        )
        VALUES (
            enrollment_audit_seq.NEXTVAL,
            :NEW.enrollment_id,
            :NEW.student_id,
            :NEW.course_id,
            'I',
            NULL,
            :NEW.status,
            NULL,
            :NEW.score,
            NULL,
            :NEW.grade,
            USER,
            SYSTIMESTAMP
        );

    ELSIF UPDATING THEN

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
        )
        VALUES (
            enrollment_audit_seq.NEXTVAL,
            :NEW.enrollment_id,
            :NEW.student_id,
            :NEW.course_id,
            'U',
            :OLD.status,
            :NEW.status,
            :OLD.score,
            :NEW.score,
            :OLD.grade,
            :NEW.grade,
            USER,
            SYSTIMESTAMP
        );

    ELSIF DELETING THEN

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
        )
        VALUES (
            enrollment_audit_seq.NEXTVAL,
            :OLD.enrollment_id,
            :OLD.student_id,
            :OLD.course_id,
            'D',
            :OLD.status,
            NULL,
            :OLD.score,
            NULL,
            :OLD.grade,
            NULL,
            USER,
            SYSTIMESTAMP
        );

    END IF;

END;
/

-- ============================================================
-- 3.2 STUDENT STATUS CASCADE TRIGGER
-- Trigger : TRG_STUDENTS_STATUS_CASCADE
-- Table   : STUDENTS
-- Timing  : AFTER UPDATE
-- Level   : ROW
-- Events  : UPDATE OF STATUS
-- Rules   : R8
-- Purpose : Drop all active enrollments when a student changes
--           from Active to another status.
-- ============================================================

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
        'Student ID ' || :NEW.student_id ||
        ': ' || SQL%ROWCOUNT ||
        ' active enrollment(s) changed to Dropped.'
    );

END;
/

-- ============================================================
-- 3.3 ENROLLMENT CAPACITY TRIGGER
-- Trigger : TRG_ENROLLMENTS_CAPACITY
-- Table   : ENROLLMENTS
-- Timing  : AFTER
-- Level   : STATEMENT
-- Events  : INSERT, UPDATE OF STATUS
-- Rules   : R4
-- Purpose : Check course capacity after the complete statement.
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE

BEGIN

    FOR r IN (
        SELECT
            c.course_id,
            c.course_name,
            c.max_students,
            COUNT(e.enrollment_id) AS active_count
        FROM courses c
        JOIN enrollments e
            ON c.course_id = e.course_id
        WHERE e.status = 'Active'
        GROUP BY
            c.course_id,
            c.course_name,
            c.max_students
        HAVING COUNT(e.enrollment_id) > c.max_students
    )
    LOOP

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            r.course_name ||
            ' has ' || r.active_count ||
            ' active enrollments, exceeding capacity of ' ||
            r.max_students
        );

    END LOOP;

END;
/

-- ============================================================
-- 3.4 ENROLLMENT MAINTENANCE TRIGGER
-- Trigger : TRG_ENROLLMENTS_MAINTENANCE
-- Table   : ENROLLMENTS
-- Timing  : BEFORE
-- Level   : STATEMENT
-- Events  : INSERT, UPDATE, DELETE
-- Rules   : R10
-- Purpose : Reject enrollment changes during maintenance mode.
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN

    IF trg_support_pkg.is_maintenance_mode() THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'Enrollment changes are currently disabled'
        );

    END IF;

END;
/

-- ============================================================
-- END OF PHASE 3
-- ============================================================
