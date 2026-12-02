-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Purpose : Record each enrollment change in ENROLLMENT_AUDIT
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Ghislaine Isimbi | ID: 28036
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
        v_action := 'I';
    ELSIF UPDATING THEN
        v_action := 'U';
    ELSE
        v_action := 'D';
    END IF;

    IF DELETING THEN
        v_enrollment_id := :OLD.enrollment_id;
        v_student_id    := :OLD.student_id;
        v_course_id     := :OLD.course_id;
    ELSE
        v_enrollment_id := :NEW.enrollment_id;
        v_student_id    := :NEW.student_id;
        v_course_id     := :NEW.course_id;
    END IF;

    INSERT INTO enrollment_audit (
        audit_id, enrollment_id, student_id, course_id, action,
        old_status, new_status, old_score, new_score, old_grade, new_grade
    ) VALUES (
        enrollment_audit_seq.NEXTVAL,
        v_enrollment_id, v_student_id, v_course_id, v_action,
        :OLD.status, :NEW.status,
        :OLD.score,  :NEW.score,
        :OLD.grade,  :NEW.grade
    );
END;
/
--VREFICATION
SELECT o.object_name AS trigger_name,
       o.status AS compile_status,
       t.status AS trigger_status
FROM user_objects o
JOIN user_triggers t ON t.trigger_name = o.object_name
WHERE o.object_type = 'TRIGGER'
  AND o.object_name = 'TRG_ENROLLMENTS_AUDIT';

SAVEPOINT before_audit_test;

UPDATE enrollments
SET score = 87.3
WHERE enrollment_id = 16;

SELECT enrollment_id, action,
       old_score, new_score,
       old_grade, new_grade,
       changed_by, changed_at
FROM enrollment_audit
WHERE enrollment_id = 16
ORDER BY audit_id;

ROLLBACK TO before_audit_test;

SELECT enrollment_id, score, grade
FROM enrollments
WHERE enrollment_id = 16;

SELECT COUNT(*) AS audit_rows_after_rollback
FROM enrollment_audit
WHERE enrollment_id = 16;


-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Purpose : Drop Active enrollments when a student stops being Active
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Ghislaine Isimbi | ID: 28036
-- ===========================================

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
        'Active enrollments dropped: ' || SQL%ROWCOUNT
    );
END;
/
--VERIFICATION
SET SERVEROUTPUT ON

SAVEPOINT before_cascade_test;

UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

SELECT enrollment_id, action, old_status, new_status
FROM enrollment_audit
WHERE student_id = 1049
ORDER BY audit_id;

ROLLBACK TO before_cascade_test;

SELECT student_id, status
FROM students
WHERE student_id = 1049;

SELECT enrollment_id, status
FROM enrollments
WHERE student_id = 1049
ORDER BY enrollment_id;

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Purpose : Reject statements that leave a course over capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Ghislaine Isimbi | ID: 28036
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
BEGIN
    FOR over_capacity IN (
        SELECT c.course_code,
               c.max_students,
               COUNT(*) AS active_count
        FROM courses c
        JOIN enrollments e ON e.course_id = c.course_id
        WHERE e.status = 'Active'
        GROUP BY c.course_id, c.course_code, c.max_students
        HAVING COUNT(*) > c.max_students
    ) LOOP
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            over_capacity.course_code || ' has '
            || over_capacity.active_count || ' Active enrollments for '
            || over_capacity.max_students || ' seats'
        );
    END LOOP;
END;
/
-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Purpose : Block enrollment changes during maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Ghislaine Isimbi | ID: 28036
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    -- One check before the statement can block it before any rows change.
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode
        );
    END IF;
END;
/