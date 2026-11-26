
-- ============================================================
-- ASSIGNMENT 6
-- PHASE 3: AUDIT, CASCADE AND STATEMENT-LEVEL TRIGGERS
--
-- Author: ISARO ROXANE
-- Student ID: 28762
-- Schema: LECTURER
-- Database: XEPDB1
--
-- TRIGGERS:
-- 1. TRG_ENROLLMENTS_AUDIT
-- 2. TRG_STUDENTS_STATUS_CASCADE
-- 3. TRG_ENROLLMENTS_CAPACITY
-- 4. TRG_ENROLLMENTS_MAINTENANCE
--
-- RULES:
-- R4  - Course capacity enforcement
-- R7  - Enrollment audit logging
-- R8  - Student status cascade
-- R10 - Maintenance mode protection
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- TRIGGER 1: TRG_ENROLLMENTS_AUDIT
--
-- Table   : ENROLLMENTS
-- Timing  : AFTER
-- Level   : ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Purpose : Records every enrollment change in
--           ENROLLMENT_AUDIT.
-- Author  : ISARO ROXANE | ID: 28762
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE
ON enrollments
FOR EACH ROW

DECLARE
    v_action        CHAR(1);
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_student_id    enrollments.student_id%TYPE;
    v_course_id     enrollments.course_id%TYPE;

BEGIN

    -- Identify the operation and obtain the relevant IDs.
    IF INSERTING THEN

        v_action := 'I';
        v_enrollment_id := :NEW.enrollment_id;
        v_student_id := :NEW.student_id;
        v_course_id := :NEW.course_id;

    ELSIF UPDATING THEN

        v_action := 'U';
        v_enrollment_id := :NEW.enrollment_id;
        v_student_id := :NEW.student_id;
        v_course_id := :NEW.course_id;

    ELSIF DELETING THEN

        v_action := 'D';
        v_enrollment_id := :OLD.enrollment_id;
        v_student_id := :OLD.student_id;
        v_course_id := :OLD.course_id;

    END IF;

    -- Insert the old and new values into the audit table.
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

END;
/

-- ============================================================
-- TRIGGER 2: TRG_STUDENTS_STATUS_CASCADE
--
-- Table   : STUDENTS
-- Timing  : AFTER
-- Level   : ROW
-- Events  : UPDATE OF status
-- Rules   : R8
-- Purpose : When a student changes from Active to another
--           status, all Active enrollments become Dropped.
-- Author  : ISARO ROXANE | ID: 28762
-- ============================================================

CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status
ON students
FOR EACH ROW
WHEN (
    OLD.status = 'Active'
    AND NEW.status <> 'Active'
)

BEGIN

    -- Change all Active enrollments belonging to this student.
    UPDATE enrollments
    SET status = 'Dropped'
    WHERE student_id = :NEW.student_id
    AND status = 'Active';

    -- Display the number of changed enrollments.
    DBMS_OUTPUT.PUT_LINE(
        'Status cascade: ' ||
        SQL%ROWCOUNT ||
        ' active enrollment(s) changed to Dropped for student ' ||
        :NEW.student_id
    );

END;
/

-- ============================================================
-- TRIGGER 3: TRG_ENROLLMENTS_CAPACITY
--
-- Table   : ENROLLMENTS
-- Timing  : AFTER
-- Level   : STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Purpose : Prevents the number of Active enrollments from
--           exceeding a course's maximum capacity.
--
-- IMPORTANT:
-- This is a statement-level trigger because it checks
-- multiple rows in ENROLLMENTS. It avoids the mutating-table
-- problem that can occur in a row-level trigger.
--
-- Author  : ISARO ROXANE | ID: 28762
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status
ON enrollments

DECLARE
    v_course_code courses.course_code%TYPE;
    v_active_count NUMBER;
    v_max_students NUMBER;

BEGIN

    -- Find any course exceeding its maximum capacity.
    FOR r IN (
        SELECT
            c.course_code,
            COUNT(e.enrollment_id) AS active_count,
            c.max_students
        FROM courses c
        JOIN enrollments e
            ON c.course_id = e.course_id
        WHERE e.status = 'Active'
        GROUP BY
            c.course_id,
            c.course_code,
            c.max_students
        HAVING COUNT(e.enrollment_id) > c.max_students
    )
    LOOP

        v_course_code := r.course_code;
        v_active_count := r.active_count;
        v_max_students := r.max_students;

        -- Raise the standard course capacity error.
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'Course ' || v_course_code ||
            ' has ' || v_active_count ||
            ' active enrollments; maximum capacity is ' ||
            v_max_students
        );

    END LOOP;

END;
/

-- ============================================================
-- TRIGGER 4: TRG_ENROLLMENTS_MAINTENANCE
--
-- Table   : ENROLLMENTS
-- Timing  : BEFORE
-- Level   : STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Purpose : Blocks enrollment changes when maintenance mode
--           is ON.
--
-- IMPORTANT:
-- Statement-level timing prevents the operation before
-- individual enrollment rows are processed.
--
-- Author  : ISARO ROXANE | ID: 28762
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE
ON enrollments

BEGIN

    IF trg_support_pkg.is_maintenance_mode THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'Enrollment changes are blocked while maintenance mode is ON'
        );

    END IF;

END;
/

-- ============================================================
-- PART 5: VERIFY TRIGGER COMPILATION
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT PHASE 3 - TRIGGER COMPILATION VERIFICATION
PROMPT ==========================================

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_type = 'TRIGGER'
AND object_name IN (
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE'
)
ORDER BY object_name;

-- ============================================================
-- PART 6: CHECK TRIGGER COMPILATION ERRORS
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT PHASE 3 - COMPILATION ERROR CHECK
PROMPT ==========================================

SELECT
    name,
    type,
    line,
    position,
    text
FROM user_errors
WHERE name IN (
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE'
)
ORDER BY name, sequence;

-- ============================================================
-- PART 7: VERIFY TRIGGERS ARE ENABLED
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT PHASE 3 - TRIGGER ENABLEMENT VERIFICATION
PROMPT ==========================================

SELECT
    trigger_name,
    table_name,
    status,
    triggering_event,
    trigger_type
FROM user_triggers
WHERE trigger_name IN (
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE'
)
ORDER BY trigger_name;

PROMPT
PROMPT ==========================================
PROMPT PHASE 3 SCRIPT COMPLETED
PROMPT ==========================================
