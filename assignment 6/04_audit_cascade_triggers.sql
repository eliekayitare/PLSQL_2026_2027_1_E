
-- 04_audit_cascade_triggers.sql
-- Phase 3: Audit, cascade, and statement-level triggers

CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
    v_action CHAR(1);
    v_enr_id NUMBER;
    v_stu_id NUMBER;
    v_crs_id NUMBER;
BEGIN
    IF INSERTING THEN
        v_action := 'I';
        v_enr_id := :NEW.enrollment_id;
        v_stu_id := :NEW.student_id;
        v_crs_id := :NEW.course_id;
    ELSIF UPDATING THEN
        v_action := 'U';
        v_enr_id := :NEW.enrollment_id;
        v_stu_id := :NEW.student_id;
        v_crs_id := :NEW.course_id;
    ELSE
        v_action := 'D';
        v_enr_id := :OLD.enrollment_id;
        v_stu_id := :OLD.student_id;
        v_crs_id := :OLD.course_id;
    END IF;

    INSERT INTO enrollment_audit (
        audit_id, enrollment_id, student_id, course_id, action,
        old_status, new_status, old_score, new_score, old_grade, new_grade,
        changed_by, changed_at
    ) VALUES (
        enrollment_audit_seq.NEXTVAL, v_enr_id, v_stu_id, v_crs_id, v_action,
        :OLD.status, :NEW.status, :OLD.score, :NEW.score, :OLD.grade, :NEW.grade,
        USER, SYSTIMESTAMP
    );
END;
/

/*
TRIGGER: trg_students_status_cascade
Table : STUDENTS
Timing : AFTER  Level: ROW (with WHEN)
Events : UPDATE OF status
Rules : R8
Author : IHIMBAZWE Gisele  ID: 28390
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
        'Cascade R8: Student ' || :NEW.student_id || ' -> ' || :NEW.status ||
        ' set ' || SQL%ROWCOUNT || ' Active enrollment(s) to Dropped.'
    );
END;
/

/*
TRIGGER: trg_enrollments_capacity
Table : ENROLLMENTS
Timing : AFTER  Level: STATEMENT
Events : INSERT OR UPDATE OF status
Rules : R4
Author : IHIMBAZWE Gisele  ID: 28390
*/
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
    CURSOR c_over IS
        SELECT c.course_code,
               c.max_students,
               COUNT(e.enrollment_id) AS active_cnt
          FROM courses c
          JOIN enrollments e ON e.course_id = c.course_id
         WHERE e.status = 'Active'
         GROUP BY c.course_id, c.course_code, c.max_students
        HAVING COUNT(e.enrollment_id) > c.max_students;

    v_rec c_over%ROWTYPE;
BEGIN
    OPEN c_over;
    FETCH c_over INTO v_rec;
    IF c_over%FOUND THEN
        CLOSE c_over;
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            v_rec.course_code || ' has ' || v_rec.active_cnt || ' of ' || v_rec.max_students || ' seats'
        );
    END IF;
    CLOSE c_over;
END;
/

/*
TRIGGER: trg_enrollments_maintenance
Table : ENROLLMENTS
Timing : BEFORE  Level: STATEMENT
Events : INSERT OR UPDATE OR DELETE
Rules : R10
Author : IHIMBAZWE Gisele  ID: 28390
*/
-- Statement-level is used so the entire DML statement is rejected once up front
-- before any row-level validation, cascade, or audit triggers execute.
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'DML blocked during maintenance window'
        );
    END IF;
END;
/
