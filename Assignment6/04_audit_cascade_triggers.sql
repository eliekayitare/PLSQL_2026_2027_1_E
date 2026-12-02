-- ===========================================
-- Phase 3 : Audit, cascade and statement-level triggers
-- Author  : [Your Name] | ID: [Your ID]
-- ===========================================

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : [Your Name] | ID: [Your ID]
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
  v_action CHAR(1);
BEGIN
  v_action := CASE WHEN INSERTING THEN 'I' WHEN UPDATING THEN 'U' ELSE 'D' END;

  INSERT INTO enrollment_audit
    (audit_id, enrollment_id, student_id, course_id, action,
     old_status, new_status, old_score, new_score, old_grade, new_grade)
  VALUES
    (enrollment_audit_seq.NEXTVAL,
     COALESCE(:NEW.enrollment_id, :OLD.enrollment_id),
     COALESCE(:NEW.student_id,    :OLD.student_id),
     COALESCE(:NEW.course_id,     :OLD.course_id),
     v_action,
     :OLD.status, :NEW.status,
     :OLD.score,  :NEW.score,
     :OLD.grade,  :NEW.grade);
END trg_enrollments_audit;
/

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : [Your Name] | ID: [Your ID]
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
  UPDATE enrollments
  SET    status = 'Dropped'
  WHERE  student_id = :NEW.student_id
  AND    status = 'Active';
  DBMS_OUTPUT.PUT_LINE('Student ' || :NEW.student_id || ': ' || SQL%ROWCOUNT ||
                       ' enrollment(s) set to Dropped');
END trg_students_status_cascade;
/

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : [Your Name] | ID: [Your ID]
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
BEGIN
  -- Statement level: the table is not mutating any more, so we may query it.
  FOR r IN (SELECT c.course_code, c.max_students, COUNT(*) AS taken
            FROM   enrollments e
            JOIN   courses c ON c.course_id = e.course_id
            WHERE  e.status = 'Active'
            GROUP  BY c.course_code, c.max_students
            HAVING COUNT(*) > c.max_students) LOOP
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                r.course_code || ' has ' || r.taken || ' of ' ||
                                r.max_students || ' seats taken');
  END LOOP;
END trg_enrollments_capacity;
/

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Why statement level: maintenance mode does not depend on any row; one check
-- per statement is enough and it blocks the statement before any row is touched
-- (also when the statement affects 0 rows).
-- Author  : [Your Name] | ID: [Your ID]
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
  IF trg_support_pkg.is_maintenance_mode THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode);
  END IF;
END trg_enrollments_maintenance;
/
