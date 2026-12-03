
-- =====================================================
-- AUCA REGISTRAR MODULE - ASSIGNMENT 6
-- PHASE 3: AUDIT, CASCADE AND STATEMENT-LEVEL TRIGGERS
-- Student: [Ishimwe vanessa]
-- Student ID: [27968]
-- =====================================================

SET SERVEROUTPUT ON;

-- =====================================================
-- TRIGGER 1: TRG_ENROLLMENTS_AUDIT
-- Table   : ENROLLMENTS
-- Timing  : AFTER
-- Level   : ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Purpose : Record every enrollment change
-- =====================================================

CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
BEGIN

    -- Record an INSERT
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
            new_grade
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
            :NEW.grade
        );

    -- Record an UPDATE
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
            new_grade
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
            :NEW.grade
        );

    -- Record a DELETE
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
            new_grade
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
            NULL
        );

    END IF;

END;
/

-- =====================================================
-- TRIGGER 2: TRG_STUDENTS_STATUS_CASCADE
-- Table   : STUDENTS
-- Timing  : AFTER
-- Level   : ROW
-- Events  : UPDATE OF STATUS
-- Rules   : R8
-- Purpose : Drop active enrollments when a student
--           changes from Active to another status
-- =====================================================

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
        SQL%ROWCOUNT ||
        ' active enrollment(s) changed to Dropped for student ' ||
        :NEW.student_id
    );

END;
/

-- =====================================================
-- TRIGGER 3: TRG_ENROLLMENTS_CAPACITY
-- Table   : ENROLLMENTS
-- Timing  : AFTER
-- Level   : STATEMENT
-- Events  : INSERT OR UPDATE OF STATUS
-- Rules   : R4
-- Purpose : Prevent active enrollments from exceeding
--           course capacity
--
-- Statement-level is used because this trigger checks
-- multiple rows in the ENROLLMENTS table. A row-level
-- trigger querying its own table causes ORA-04091.
-- =====================================================

CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
BEGIN

    FOR r IN (
        SELECT c.course_id,
               c.course_code,
               c.max_students,
               COUNT(e.enrollment_id) AS active_count
        FROM courses c
        JOIN enrollments e
          ON e.course_id = c.course_id
        WHERE e.status = 'Active'
        GROUP BY c.course_id,
                 c.course_code,
                 c.max_students
        HAVING COUNT(e.enrollment_id) > c.max_students
    )
    LOOP

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'Course ' || r.course_code ||
            ' has ' || r.active_count ||
            ' active enrollments but capacity is ' ||
            r.max_students
        );

    END LOOP;

END;
/

-- =====================================================
-- TRIGGER 4: TRG_ENROLLMENTS_MAINTENANCE
-- Table   : ENROLLMENTS
-- Timing  : BEFORE
-- Level   : STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Purpose : Prevent changes during maintenance mode
--
-- Statement-level is used because maintenance mode
-- applies to the whole SQL statement, not individual
-- enrollment rows.
-- =====================================================

CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN

    IF trg_support_pkg.is_maintenance_mode THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'Changes to ENROLLMENTS are temporarily disabled'
        );

    END IF;

END;
/

-- =====================================================
-- PHASE 3: CHECK TRIGGER STATUS
-- =====================================================

PROMPT
PROMPT =========================================
PROMPT PHASE 3 - TRIGGER STATUS
PROMPT =========================================

SELECT trigger_name,
       table_name,
       trigger_type,
       triggering_event,
       status
FROM user_triggers
WHERE trigger_name IN (
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE'
)
ORDER BY trigger_name;

-- =====================================================
-- CHECK COMPILATION ERRORS
-- =====================================================

PROMPT
PROMPT =========================================
PROMPT PHASE 3 - COMPILATION ERRORS
PROMPT =========================================

SELECT name,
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

-- =====================================================
-- END OF PHASE 3
-- =====================================================

PROMPT
PROMPT =========================================
PROMPT PHASE 3 SCRIPT COMPLETED
PROMPT =========================================
