SET SERVEROUTPUT ON;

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
-- TRIGGER 2: TRG_STUDENTS_STATUS_CASCADE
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
        'Student ' || :NEW.student_id ||
        ': ' || SQL%ROWCOUNT ||
        ' active enrollment(s) changed to Dropped.'
    );

END;
/


-- ============================================================
-- TRIGGER 3: TRG_ENROLLMENTS_CAPACITY
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE

BEGIN

    FOR course_rec IN (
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

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'Course ' || course_rec.course_code ||
            ' has ' || course_rec.active_count ||
            ' active enrollments but capacity is ' ||
            course_rec.max_students
        );

    END LOOP;

END;
/


-- ============================================================
-- TRIGGER 4: TRG_ENROLLMENTS_MAINTENANCE
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN

    IF trg_support_pkg.is_maintenance_mode() THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'Enrollment changes are blocked during maintenance mode.'
        );

    END IF;

END;
/


-- ============================================================
-- PHASE 3: VERIFY TRIGGER STATUS
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT PHASE 3 - TRIGGER STATUS
PROMPT ==========================================

SELECT
    trigger_name,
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


-- ============================================================
-- PHASE 3: CHECK COMPILATION ERRORS
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT PHASE 3 - COMPILATION ERRORS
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


PROMPT
PROMPT ==========================================
PROMPT PHASE 3 SCRIPT COMPLETED
PROMPT ==========================================
