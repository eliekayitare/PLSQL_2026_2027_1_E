
-- ============================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA - TRIGGERS
-- PHASE 3: AUDIT, CASCADE AND STATEMENT-LEVEL TRIGGERS
-- Course: INSY 8311 - Database Development with PL/SQL
-- Author: Umwali Keza Kenia
-- Student ID: 29079
-- ============================================================


-- ============================================================
-- 3.1 (8 pts) - R7
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Umwali Keza Kenia | ID: 29079
-- Purpose : Record every enrollment INSERT, UPDATE and DELETE
--           in the ENROLLMENT_AUDIT table.
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
BEGIN
    -- R7: Record an enrollment INSERT.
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

    -- R7: Record an enrollment UPDATE.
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

    -- R7: Record an enrollment DELETE.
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
-- 3.2 (6 pts) - R8
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Umwali Keza Kenia | ID: 29079
-- Purpose : Drop all Active enrollments when a student's
--           status changes from Active to another status.
-- ============================================================

CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
    -- R8: Change this student's Active enrollments to Dropped.
    UPDATE enrollments
    SET status = 'Dropped'
    WHERE student_id = :NEW.student_id
      AND status = 'Active';

    -- Display the number of enrollment rows changed.
    DBMS_OUTPUT.PUT_LINE(
        'Student ID ' || :NEW.student_id ||
        ': ' || SQL%ROWCOUNT ||
        ' Active enrollment(s) changed to Dropped.'
    );
END;
/


-- ============================================================
-- 3.3 (6 pts) - R4
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Umwali Keza Kenia | ID: 29079
-- Purpose : Check course capacity after the complete DML
--           statement has finished.
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
BEGIN
    -- R4: Find any course whose Active enrollment count
    -- exceeds its maximum capacity.
    FOR r IN (
        SELECT c.course_code,
               COUNT(*) AS active_count,
               c.max_students
        FROM courses c
        JOIN enrollments e
          ON e.course_id = c.course_id
        WHERE e.status = 'Active'
        GROUP BY c.course_id,
                 c.course_code,
                 c.max_students
        HAVING COUNT(*) > c.max_students
    )
    LOOP
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'Course ' || r.course_code ||
            ' has ' || r.active_count ||
            ' Active enrollments but capacity is ' ||
            r.max_students
        );
    END LOOP;
END;
/


-- ============================================================
-- 3.4 (5 pts) - R10
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Umwali Keza Kenia | ID: 29079
-- Purpose : Reject enrollment DML statements while maintenance
--           mode is enabled.
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    -- A statement-level trigger is appropriate because
    -- maintenance mode applies to the entire DML statement,
    -- rather than to individual enrollment rows.
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'Enrollment changes are blocked during maintenance mode'
        );
    END IF;
END;
/


-- ============================================================
-- PHASE 3: ENABLE THE FOUR REQUIRED TRIGGERS
-- ============================================================

ALTER TRIGGER trg_enrollments_audit ENABLE;
ALTER TRIGGER trg_students_status_cascade ENABLE;
ALTER TRIGGER trg_enrollments_capacity ENABLE;
ALTER TRIGGER trg_enrollments_maintenance ENABLE;


-- ============================================================
-- PHASE 3: TRIGGER COMPILATION VERIFICATION
-- ============================================================

PROMPT ==========================================
PROMPT PHASE 3 - TRIGGER COMPILATION STATUS
PROMPT ==========================================

SELECT object_name,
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
-- PHASE 3: TRIGGER ENABLEMENT VERIFICATION
-- ============================================================

PROMPT ==========================================
PROMPT PHASE 3 - TRIGGER ENABLEMENT
PROMPT ==========================================

SELECT trigger_name,
       status
FROM user_triggers
WHERE trigger_name IN (
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE'
)
ORDER BY trigger_name;


-- ============================================================
-- PHASE 3: COMPILATION ERROR CHECK
-- ============================================================

PROMPT ==========================================
PROMPT PHASE 3 - COMPILATION ERRORS
PROMPT ==========================================

SELECT name,
       type,
       line,
       position,
       text
FROM user_errors
WHERE type = 'TRIGGER'
AND name IN (
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE'
)
ORDER BY name, sequence;
