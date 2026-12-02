
-- =====================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA
-- Trigger: TRG_ENROLLMENTS_AUDIT
-- Purpose: Records enrollment INSERT, UPDATE and DELETE
--          operations in the enrollment audit table.
-- Table: ENROLLMENTS
-- Timing: AFTER
-- Level: ROW
-- Events: INSERT OR UPDATE OR DELETE
-- Rules Enforced: R7
-- Author: Mugisha Francois
-- Student ID: 20251SEN149
-- =====================================================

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
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA
-- Trigger: TRG_STUDENTS_STATUS_CASCADE
-- Purpose: Automatically drops active enrollments when
--          a student's status changes from Active.
-- Table: STUDENTS
-- Timing: AFTER
-- Level: ROW
-- Events: UPDATE OF STATUS
-- Rules Enforced: R8
-- Author: Mugisha Francois
-- Student ID: 20251SEN149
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
END;
/


-- =====================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA
-- Trigger: TRG_ENROLLMENTS_CAPACITY
-- Purpose: Prevents active enrollments from exceeding
--          course maximum capacity.
-- Table: ENROLLMENTS
-- Timing: AFTER
-- Level: STATEMENT
-- Events: INSERT OR UPDATE OF STATUS
-- Rules Enforced: R4
-- Author: Mugisha Francois
-- Student ID: 20251SEN149
-- =====================================================

CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
    v_violation_count NUMBER;
BEGIN
    -- Count courses whose active enrollments exceed capacity
    SELECT COUNT(*)
    INTO v_violation_count
    FROM (
        SELECT e.course_id
        FROM enrollments e
        JOIN courses c
            ON c.course_id = e.course_id
        WHERE e.status = 'Active'
        GROUP BY e.course_id, c.max_students
        HAVING COUNT(*) > c.max_students
    );

    -- Reject the statement if any course exceeds capacity
    IF v_violation_count > 0 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'Active enrollments exceed course capacity'
        );
    END IF;
END;
/

-- =====================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA
-- Trigger: TRG_ENROLLMENTS_MAINTENANCE
-- Purpose: Blocks enrollment changes during maintenance.
-- Table: ENROLLMENTS
-- Timing: BEFORE
-- Level: STATEMENT
-- Events: INSERT OR UPDATE OR DELETE
-- Rules Enforced: R10
-- Author: Mugisha Francois
-- Student ID: 20251SEN149
-- =====================================================

CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode() THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'Enrollment changes are blocked during maintenance'
        );
    END IF;
END;
/

-- =====================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA
-- Trigger: TRG_ENROLLMENTS_MAINTENANCE
-- Purpose: Blocks enrollment changes during maintenance.
-- Table: ENROLLMENTS
-- Timing: BEFORE
-- Level: STATEMENT
-- Events: INSERT OR UPDATE OR DELETE
-- Rules Enforced: R10
-- Author: Mugisha Francois
-- Student ID: 20251SEN149
-- =====================================================

CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode() THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'Enrollment changes are blocked during maintenance'
        );
    END IF;
END;
/