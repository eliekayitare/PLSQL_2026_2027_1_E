-- =====================================================================
-- FILE   : 04_audit_cascade_triggers.sql
-- PHASE  : 3 - Audit, Cascade and Statement-Level Triggers 
-- AUTHOR : Hornella Murerwa | ID: 28229
-- COURSE : INSY 8311 - Database Development with PL/SQL
-- =====================================================================
-- Four more triggers covering R4, R7, R8 and R10.  Mixes row-level
-- (audit, cascade) with statement-level (capacity, maintenance).
-- =====================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED

-- =====================================================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7 (every change recorded in ENROLLMENT_AUDIT)
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
    AFTER INSERT OR UPDATE OR DELETE ON enrollments
    FOR EACH ROW
DECLARE
    v_action        CHAR(1);
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_student_id    enrollments.student_id%TYPE;
    v_course_id     enrollments.course_id%TYPE;
    v_old_status    enrollments.status%TYPE;
    v_new_status    enrollments.status%TYPE;
    v_old_score     enrollments.score%TYPE;
    v_new_score     enrollments.score%TYPE;
    v_old_grade     enrollments.grade%TYPE;
    v_new_grade     enrollments.grade%TYPE;
BEGIN
    IF INSERTING THEN
        v_action        := 'I';
        v_enrollment_id := :NEW.enrollment_id;
        v_student_id    := :NEW.student_id;
        v_course_id     := :NEW.course_id;
        v_old_status    := NULL;         v_new_status := :NEW.status;
        v_old_score     := NULL;         v_new_score  := :NEW.score;
        v_old_grade     := NULL;         v_new_grade  := :NEW.grade;

    ELSIF UPDATING THEN
        v_action        := 'U';
        v_enrollment_id := :NEW.enrollment_id;
        v_student_id    := :NEW.student_id;
        v_course_id     := :NEW.course_id;
        v_old_status    := :OLD.status;  v_new_status := :NEW.status;
        v_old_score     := :OLD.score;   v_new_score  := :NEW.score;
        v_old_grade     := :OLD.grade;   v_new_grade  := :NEW.grade;

    ELSIF DELETING THEN
        v_action        := 'D';
        v_enrollment_id := :OLD.enrollment_id;
        v_student_id    := :OLD.student_id;
        v_course_id     := :OLD.course_id;
        v_old_status    := :OLD.status;  v_new_status := NULL;
        v_old_score     := :OLD.score;   v_new_score  := NULL;
        v_old_grade     := :OLD.grade;   v_new_grade  := NULL;
    END IF;

    INSERT INTO enrollment_audit (
        audit_id, enrollment_id, student_id, course_id, action,
        old_status, new_status,
        old_score,  new_score,
        old_grade,  new_grade)
    VALUES (
        enrollment_audit_seq.NEXTVAL,
        v_enrollment_id, v_student_id, v_course_id, v_action,
        v_old_status, v_new_status,
        v_old_score,  v_new_score,
        v_old_grade,  v_new_grade);
END;
/
SHOW ERRORS

-- =====================================================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN clause)
-- Events  : UPDATE OF status
-- Rules   : R8 (when a student leaves 'Active', drop their Active
--               enrollments to 'Dropped')
-- Note    : The WHEN clause means the body only runs when the status
--           really changed FROM 'Active' to something else.  The UPDATE
--           inside the body fires the ENROLLMENTS triggers for each
--           affected row (audit + validation).
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
    AFTER UPDATE OF status ON students
    FOR EACH ROW
    WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
DECLARE
    v_cnt NUMBER;
BEGIN
    UPDATE enrollments
    SET    status = 'Dropped'
    WHERE  student_id = :NEW.student_id
    AND    status     = 'Active';

    v_cnt := SQL%ROWCOUNT;
    DBMS_OUTPUT.PUT_LINE('Cascade: student ' || :NEW.student_id
        || ' became ' || :NEW.status
        || ' -> ' || v_cnt || ' enrollment(s) set to Dropped');
END;
/
SHOW ERRORS

-- =====================================================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4 (no course may exceed max_students)
-- Note    : Must be STATEMENT-level because a row-level trigger on
--           ENROLLMENTS cannot query ENROLLMENTS (ORA-04091,
--           mutating-table).  Once the statement is complete the
--           table is stable and we can run one GROUP BY / HAVING
--           query to find any over-capacity course.
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
    AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
    v_code  courses.course_code%TYPE;
    v_cnt   NUMBER;
    v_max   NUMBER;
BEGIN
    BEGIN
        SELECT c.course_code, COUNT(e.enrollment_id), c.max_students
        INTO   v_code, v_cnt, v_max
        FROM   courses c
        JOIN   enrollments e ON e.course_id = c.course_id
        WHERE  e.status = 'Active'
        GROUP  BY c.course_id, c.course_code, c.max_students
        HAVING COUNT(e.enrollment_id) > c.max_students
        FETCH  FIRST 1 ROWS ONLY;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN;   -- no over-capacity course, all good
    END;

    trg_support_pkg.raise_error(
        trg_support_pkg.c_err_course_full,
        v_code || ' has ' || v_cnt || ' Active of ' || v_max || ' seats');
END;
/
SHOW ERRORS

-- =====================================================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10 (no changes to ENROLLMENTS while maintenance mode is ON)
-- Note    : STATEMENT-level because the rule applies to the whole
--           statement, not to individual rows: the right moment to
--           refuse is once, before any row is touched, not once per row.
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
    BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'Registrar is in maintenance mode, try again later');
    END IF;
END;
/
SHOW ERRORS

PROMPT ==========================================================
PROMPT  Phase 3 complete.  Status of ALL triggers in the schema:
PROMPT ==========================================================
COLUMN trigger_name FORMAT A32
COLUMN table_name   FORMAT A14
COLUMN trigger_type FORMAT A22
COLUMN status       FORMAT A10

SELECT trigger_name, table_name, trigger_type, status
FROM   user_triggers
ORDER  BY trigger_name;
