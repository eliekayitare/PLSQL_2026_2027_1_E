-- ===========================================
-- FILE    : 04_audit_cascade_triggers.sql
-- PHASE   : Phase 3 - Audit, Cascade & Statement Triggers
-- RULES   : R4, R7, R8, R10
-- Author  : MUHIRE Daddy | ID: 29637
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : MUHIRE Daddy | ID: 29637
-- ===========================================
BEGIN
    -- Statement-level avoids repeating maintenance checks per row and rejects
    -- the statement up front before row-level triggers execute.
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'DML blocked on ENROLLMENTS'
        );
    END IF;
END trg_enrollments_maintenance;
/

CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : MUHIRE Daddy | ID: 29637
-- ===========================================
DECLARE
    v_action CHAR(1);
    v_enr_id enrollments.enrollment_id%TYPE;
    v_stu_id enrollments.student_id%TYPE;
    v_crs_id enrollments.course_id%TYPE;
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
    ELSIF DELETING THEN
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
END trg_enrollments_audit;
/

CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (WHEN)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : MUHIRE Daddy | ID: 29637
-- ===========================================
BEGIN
    UPDATE enrollments
       SET status = 'Dropped'
     WHERE student_id = :NEW.student_id
       AND status = 'Active';

    DBMS_OUTPUT.PUT_LINE(
        'Cascade R8: Student ' || :NEW.student_id || ' -> ' || :NEW.status ||
        ' | Active enrollments dropped: ' || SQL%ROWCOUNT
    );
END trg_students_status_cascade;
/

CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : MUHIRE Daddy | ID: 29637
-- ===========================================
DECLARE
    v_full_courses VARCHAR2(1000);
BEGIN
    SELECT LISTAGG(course_code || ' (' || active_cnt || '/' || max_capacity || ')', ', ')
               WITHIN GROUP (ORDER BY course_code)
      INTO v_full_courses
      FROM (
          SELECT c.course_code,
                 c.max_capacity,
                 COUNT(e.enrollment_id) AS active_cnt
            FROM courses c
            JOIN enrollments e ON e.course_id = c.course_id
           WHERE e.status = 'Active'
           GROUP BY c.course_id, c.course_code, c.max_capacity
          HAVING COUNT(e.enrollment_id) > c.max_capacity
      );

    IF v_full_courses IS NOT NULL THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            v_full_courses
        );
    END IF;
END trg_enrollments_capacity;
/