-- ============================================================================
-- 04_audit_cascade_triggers.sql
-- Author : Iranzi Fidele | ID: 29604
-- Phase 3: Audit, Cascade, and Statement-Level Triggers (R4, R7, R8, R10)
-- ============================================================================

/*
TRIGGER: trg_enrollments_audit
Table  : ENROLLMENTS
Timing : AFTER     Level: ROW
Events : INSERT OR UPDATE OR DELETE
Rules  : R7
Author : Iranzi Fidele | ID: 29604
*/
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
    v_action CHAR(1);
BEGIN
    IF INSERTING THEN
        v_action := 'I';
    ELSIF UPDATING THEN
        v_action := 'U';
    ELSE
        v_action := 'D';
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
        NVL(:NEW.enrollment_id, :OLD.enrollment_id),
        NVL(:NEW.student_id, :OLD.student_id),
        NVL(:NEW.course_id, :OLD.course_id),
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

/*
TRIGGER: trg_students_status_cascade
Table  : STUDENTS
Timing : AFTER     Level: ROW
Events : UPDATE OF status
Rules  : R8
Author : Iranzi Fidele | ID: 29604
*/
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
        'Cascade R8: ' || SQL%ROWCOUNT ||
        ' Active enrollment(s) set to Dropped for student ' || :NEW.student_id
    );
END trg_students_status_cascade;
/

/*
TRIGGER: trg_enrollments_capacity
Table  : ENROLLMENTS
Timing : AFTER     Level: STATEMENT
Events : INSERT OR UPDATE OF status
Rules  : R4
Author : Iranzi Fidele | ID: 29604
*/
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
    v_course_code courses.course_code%TYPE;
    v_active_cnt  NUMBER;
    v_max_stud    courses.max_students%TYPE;
BEGIN
    SELECT course_code, active_cnt, max_students
      INTO v_course_code, v_active_cnt, v_max_stud
      FROM (
          SELECT c.course_code,
                 COUNT(e.enrollment_id) AS active_cnt,
                 c.max_students
            FROM courses c
            JOIN enrollments e
              ON e.course_id = c.course_id
           WHERE e.status = 'Active'
           GROUP BY c.course_id, c.course_code, c.max_students
          HAVING COUNT(e.enrollment_id) > c.max_students
           ORDER BY c.course_id
      )
     WHERE ROWNUM = 1;

    trg_support_pkg.raise_error(
        trg_support_pkg.c_err_course_full,
        v_course_code || ' has ' || v_active_cnt || ' of ' || v_max_stud || ' seats taken'
    );
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        NULL;
END trg_enrollments_capacity;
/

/*
TRIGGER: trg_enrollments_maintenance
Table  : ENROLLMENTS
Timing : BEFORE    Level: STATEMENT
Events : INSERT OR UPDATE OR DELETE
Rules  : R10
Author : Iranzi Fidele | ID: 29604
*/
-- A BEFORE STATEMENT trigger is the right level for maintenance mode because it
-- rejects the entire DML statement up front before any row-level validation,
-- cascade updates, or audit rows are processed.
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'Statement blocked while maintenance mode is ON'
        );
    END IF;
END trg_enrollments_maintenance;
/