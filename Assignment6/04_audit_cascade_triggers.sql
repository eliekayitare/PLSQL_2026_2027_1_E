SET SERVEROUTPUT ON;

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Buregeya Teta Samuella | ID: 28288
-- ===========================================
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

    INSERT INTO enrollment_audit
           (audit_id, enrollment_id, student_id, course_id, action,
            old_status, new_status, old_score, new_score, old_grade, new_grade)
    VALUES (enrollment_audit_seq.NEXTVAL,
            NVL(:NEW.enrollment_id, :OLD.enrollment_id),
            NVL(:NEW.student_id, :OLD.student_id),
            NVL(:NEW.course_id, :OLD.course_id),
            v_action,
            :OLD.status, :NEW.status,
            :OLD.score, :NEW.score,
            :OLD.grade, :NEW.grade);
END trg_enrollments_audit;
/

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (WHEN clause)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Buregeya Teta Samuella | ID: 28288
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
    UPDATE enrollments
       SET status = 'Dropped'
     WHERE student_id = :NEW.student_id
       AND status     = reg_constants_pkg.c_enrollment_active;

    DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' enrollment(s) set to Dropped for student ' || :NEW.student_id);
END trg_students_status_cascade;
/

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Buregeya Teta Samuella | ID: 28288
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
BEGIN
    FOR r IN (SELECT c.course_code, c.max_students, COUNT(*) AS active_count
                FROM courses c
                JOIN enrollments e ON e.course_id = c.course_id
               WHERE e.status = reg_constants_pkg.c_enrollment_active
               GROUP BY c.course_id, c.course_code, c.max_students
              HAVING COUNT(*) > c.max_students
               ORDER BY c.course_id)
    LOOP
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                    r.course_code || ' has ' || r.active_count
                                    || ' of ' || r.max_students || ' seats taken');
    END LOOP;
END trg_enrollments_capacity;
/

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Buregeya Teta Samuella | ID: 28288
-- Why statement level: maintenance mode is a rule about the whole statement,
-- not about any row. The check is the same for every row, so it should run
-- once, before the statement does any work, and a blocked statement then
-- touches no row at all.
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode);
    END IF;
END trg_enrollments_maintenance;
/

SELECT trigger_name, table_name, trigger_type, triggering_event, status
  FROM user_triggers
 WHERE trigger_name LIKE 'TRG\_%' ESCAPE '\'
 ORDER BY table_name, trigger_name;

SELECT name, type, line, text
  FROM user_errors
 WHERE type = 'TRIGGER';
