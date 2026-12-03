-- ============================================================
-- SCRIPT  : 04_audit_cascade_triggers.sql
-- Phase   : 3 (Audit, cascade and statement-level triggers)
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================================

-- ============================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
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

  -- :OLD is NULL for an INSERT, :NEW is NULL for a DELETE
  INSERT INTO enrollment_audit
    (audit_id, enrollment_id, student_id, course_id, action,
     old_status, new_status, old_score, new_score, old_grade, new_grade)
  VALUES
    (enrollment_audit_seq.NEXTVAL,
     NVL(:NEW.enrollment_id, :OLD.enrollment_id),
     NVL(:NEW.student_id,    :OLD.student_id),
     NVL(:NEW.course_id,     :OLD.course_id),
     v_action,
     :OLD.status, :NEW.status,
     :OLD.score,  :NEW.score,
     :OLD.grade,  :NEW.grade);
END trg_enrollments_audit;
/

SHOW ERRORS TRIGGER trg_enrollments_audit








-- ============================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
  -- Only runs when a student stops being 'Active'
  UPDATE enrollments
  SET    status = 'Dropped'
  WHERE  student_id = :NEW.student_id
  AND    status = 'Active';

  DBMS_OUTPUT.PUT_LINE('trg_students_status_cascade: ' || SQL%ROWCOUNT ||
    ' Active enrollment(s) set to Dropped for student ' || :NEW.student_id);
END trg_students_status_cascade;
/

SHOW ERRORS TRIGGER trg_students_status_cascade






-- ============================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
BEGIN
  -- Runs once, after the whole statement: the table is stable here,
  -- so it can be queried safely (no mutating-table error).
  FOR r IN (SELECT c.course_code,
                   c.max_students,
                   COUNT(*) AS active_cnt
            FROM   courses c
            JOIN   enrollments e ON e.course_id = c.course_id
            WHERE  e.status = 'Active'
            GROUP BY c.course_code, c.max_students
            HAVING COUNT(*) > c.max_students) LOOP
    -- The error undoes the whole statement
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
      r.course_code || ' has ' || r.active_cnt ||
      ' Active enrollments for ' || r.max_students || ' seats');
  END LOOP;
END trg_enrollments_capacity;
/

SHOW ERRORS TRIGGER trg_enrollments_capacity






-- ============================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
-- Why STATEMENT level: maintenance mode is a property of the whole
-- operation, not of a single row. One check per statement is enough,
-- it runs even when the statement touches 0 rows, and it stops the
-- statement before any row trigger does work.
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
  IF trg_support_pkg.is_maintenance_mode THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode,
      'ENROLLMENTS cannot be changed while the Registrar is in maintenance');
  END IF;
END trg_enrollments_maintenance;
/

SHOW ERRORS TRIGGER trg_enrollments_maintenance