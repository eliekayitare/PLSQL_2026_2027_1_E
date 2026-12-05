-- ===========================================================
-- Script : 04_audit_cascade_triggers.sql (Project 6 - Phase 3)
-- Purpose: audit (R7), cascade (R8), capacity (R4) and
--          maintenance mode (R10) triggers
-- Author : Barahira Shimwa Organ | ID: 28993
-- ===========================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Barahira Shimwa Organ | ID: 28993
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
  v_action enrollment_audit.action%TYPE;
BEGIN
  v_action := CASE WHEN INSERTING THEN 'I'
                   WHEN UPDATING  THEN 'U'
                   ELSE 'D' END;

  -- :OLD is NULL on INSERT, :NEW is NULL on DELETE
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

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Barahira Shimwa Organ | ID: 28993
-- Note    : the WHEN clause is plain SQL and cannot use package
--           constants, so 'Active' is written literally there.
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NVL(NEW.status, 'x') <> 'Active')
BEGIN
  UPDATE enrollments
     SET status = 'Dropped'
   WHERE student_id = :NEW.student_id
     AND status = reg_constants_pkg.c_status_active;

  DBMS_OUTPUT.PUT_LINE('Student ' || :NEW.student_id || ' is now '
    || :NEW.status || ': ' || SQL%ROWCOUNT || ' enrollment(s) set to Dropped');
END trg_students_status_cascade;
/

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Barahira Shimwa Organ | ID: 28993
-- Note    : statement level, so it may query ENROLLMENTS without
--           ORA-04091; it runs once after all rows are written.
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
BEGIN
  FOR r IN (SELECT c.course_code, c.max_students,
                   COUNT(*) AS active_count
              FROM courses c
              JOIN enrollments e
                ON e.course_id = c.course_id
               AND e.status = reg_constants_pkg.c_status_active
             GROUP BY c.course_id, c.course_code, c.max_students
            HAVING COUNT(*) > c.max_students)
  LOOP
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
      r.course_code || ' has ' || r.active_count || ' Active enrollments for '
      || r.max_students || ' seats');
  END LOOP;
END trg_enrollments_capacity;
/

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Barahira Shimwa Organ | ID: 28993
-- Why statement level: maintenance mode is about the whole
-- statement, not about any one row. Checking once per statement
-- is cheaper than once per row, and it also blocks statements
-- that would touch zero rows.
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
  IF trg_support_pkg.is_maintenance_mode THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode,
      'no changes to ENROLLMENTS until maintenance mode is switched off');
  END IF;
END trg_enrollments_maintenance;
/
COLUMN trigger_name FORMAT A30
COLUMN table_name   FORMAT A12
COLUMN trigger_type FORMAT A16
-- ---------- Compile check ----------
SELECT trigger_name, table_name, trigger_type, status
  FROM user_triggers
 ORDER BY table_name, trigger_name;

SELECT name, line, text FROM user_errors WHERE type = 'TRIGGER';
/