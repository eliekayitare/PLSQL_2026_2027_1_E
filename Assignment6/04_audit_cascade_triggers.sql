-- ===========================================
-- SCRIPT  : 04_audit_cascade_triggers.sql
-- Purpose : Phase 3 - audit, cascade and statement-level triggers
-- Author  : Keza Uluat Kendra | ID: 29083
-- ===========================================
SET SERVEROUTPUT ON

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Keza Uluat Kendra | ID: 29083
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
  v_action enrollment_audit.action%TYPE;
BEGIN
  v_action := CASE
                WHEN INSERTING THEN 'I'
                WHEN UPDATING  THEN 'U'
                ELSE 'D'
              END;

  INSERT INTO enrollment_audit (audit_id, enrollment_id, student_id, course_id, action,
                                old_status, new_status, old_score, new_score, old_grade, new_grade)
  VALUES (enrollment_audit_seq.NEXTVAL,
          NVL(:NEW.enrollment_id, :OLD.enrollment_id),
          NVL(:NEW.student_id, :OLD.student_id),
          NVL(:NEW.course_id, :OLD.course_id),
          v_action,
          :OLD.status, :NEW.status,
          :OLD.score,  :NEW.score,
          :OLD.grade,  :NEW.grade);
END trg_enrollments_audit;
/

SHOW ERRORS TRIGGER trg_enrollments_audit

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Keza Uluat Kendra | ID: 29083
-- ===========================================
-- The WHEN clause is plain SQL, so it cannot read package
-- constants; 'Active' is written there directly.
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND (NEW.status IS NULL OR NEW.status <> 'Active'))
BEGIN
  UPDATE enrollments
  SET status = trg_support_pkg.c_status_dropped
  WHERE student_id = :NEW.student_id
    AND status = reg_constants_pkg.c_status_active;

  DBMS_OUTPUT.PUT_LINE('trg_students_status_cascade: student ' || :NEW.student_id ||
                       ' is now ' || :NEW.status || ', ' || SQL%ROWCOUNT ||
                       ' Active enrollment(s) set to ' || trg_support_pkg.c_status_dropped);
END trg_students_status_cascade;
/

SHOW ERRORS TRIGGER trg_students_status_cascade

PROMPT ===== README question 1: capacity check in a ROW-level trigger (mutating table) =====
CREATE OR REPLACE TRIGGER trg_q1_capacity_row_demo
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
  v_active NUMBER;
  v_max    courses.max_students%TYPE;
BEGIN
  SELECT COUNT(*) INTO v_active
  FROM enrollments
  WHERE course_id = :NEW.course_id
    AND status = reg_constants_pkg.c_status_active;

  SELECT max_students INTO v_max FROM courses WHERE course_id = :NEW.course_id;

  IF v_active >= v_max THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full);
  END IF;
END trg_q1_capacity_row_demo;
/

BEGIN
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  SELECT MAX(enrollment_id) + 1, 1002, 104
  FROM enrollments;
  DBMS_OUTPUT.PUT_LINE('INSERT ... SELECT worked (no error)');
  ROLLBACK;
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('INSERT ... SELECT failed with SQLCODE ' || SQLCODE);
    DBMS_OUTPUT.PUT_LINE(SQLERRM);
    ROLLBACK;
END;
/

DROP TRIGGER trg_q1_capacity_row_demo;

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Keza Uluat Kendra | ID: 29083
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
BEGIN
  FOR r IN (SELECT c.course_code, c.max_students, COUNT(*) AS active_count
            FROM enrollments e
            JOIN courses c ON c.course_id = e.course_id
            WHERE e.status = reg_constants_pkg.c_status_active
            GROUP BY c.course_code, c.max_students
            HAVING COUNT(*) > c.max_students
            ORDER BY c.course_code) LOOP
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                r.course_code || ' has ' || r.active_count || ' of ' ||
                                r.max_students || ' seats taken');
  END LOOP;
END trg_enrollments_capacity;
/

SHOW ERRORS TRIGGER trg_enrollments_capacity

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Keza Uluat Kendra | ID: 29083
-- ===========================================
-- Statement level is right for R10: maintenance mode does not
-- depend on any row, so the check is made once per statement,
-- before a single row is touched, instead of once per row.
-- It also blocks statements that change no rows at all.
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
  IF trg_support_pkg.is_maintenance_mode THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode,
                                CASE
                                  WHEN INSERTING THEN 'INSERT'
                                  WHEN UPDATING  THEN 'UPDATE'
                                  ELSE 'DELETE'
                                END || ' on ENROLLMENTS is blocked');
  END IF;
END trg_enrollments_maintenance;
/

SHOW ERRORS TRIGGER trg_enrollments_maintenance

SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM user_triggers
ORDER BY table_name, trigger_name;
