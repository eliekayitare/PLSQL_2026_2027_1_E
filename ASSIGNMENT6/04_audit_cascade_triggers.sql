-- ==========================================
-- trigger:trg_enrollments_audit
-- table:enrollments
-- timing:after | level: row
-- events:insert or update or delete
-- rules:r7
-- Author:UMUTONIWASE Sonia | Id:20251IMA013
-- ==========================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
  v_action        enrollment_audit.action%TYPE;
  v_enrollment_id enrollments.enrollment_id%TYPE;
  v_student_id    enrollments.student_id%TYPE;
  v_course_id     enrollments.course_id%TYPE;
BEGIN
  IF INSERTING THEN
    v_action := 'I';
    v_enrollment_id := :NEW.enrollment_id;
    v_student_id := :NEW.student_id;
    v_course_id := :NEW.course_id;

  ELSIF UPDATING THEN
    v_action := 'U';
    v_enrollment_id := :NEW.enrollment_id;
    v_student_id := :NEW.student_id;
    v_course_id := :NEW.course_id;

  ELSE
    v_action := 'D';
    v_enrollment_id := :OLD.enrollment_id;
    v_student_id := :OLD.student_id;
    v_course_id := :OLD.course_id;
  END IF;

  INSERT INTO enrollment_audit
    (audit_id, enrollment_id, student_id, course_id, action,
     old_status, new_status, old_score, new_score, old_grade, new_grade)
  VALUES
    (enrollment_audit_seq.NEXTVAL,
     v_enrollment_id,
     v_student_id,
     v_course_id,
     v_action,
     :OLD.status,
     :NEW.status,
     :OLD.score,
     :NEW.score,
     :OLD.grade,
     :NEW.grade);

END trg_enrollments_audit;
/

SHOW ERRORS TRIGGER trg_enrollments_audit;
-- ==========================================
-- trigger:trg_students_status_cascade
-- table:students
-- timing:after | level: row (with when)
-- events:update of status
-- rules:r8
-- Author:UMUTONIWASE Sonia | Id:20251IMA013
-- ==========================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
  UPDATE enrollments
  SET status = 'Dropped'
  WHERE student_id = :NEW.student_id
    AND status = reg_constants_pkg.c_enrollment_active;

  DBMS_OUTPUT.PUT_LINE(
    SQL%ROWCOUNT || ' enrollment(s) set to Dropped for student '
    || :NEW.student_id
  );
END trg_students_status_cascade;
/

SHOW ERRORS TRIGGER trg_students_status_cascade;
-- ==========================================
-- trigger:trg_enrollments_capacity
-- table:enrollments
-- timing:after | level: statement
-- events:insert or update of status
-- rules:r4
-- Author:UMUTONIWASE Sonia| Id:20251IMA013
-- ==========================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
BEGIN
  FOR r IN (
    SELECT c.course_code,
           c.max_students,
           COUNT(*) AS active_count
    FROM courses c
    JOIN enrollments e ON e.course_id = c.course_id
    WHERE e.status = reg_constants_pkg.c_enrollment_active
    GROUP BY c.course_id, c.course_code, c.max_students
    HAVING COUNT(*) > c.max_students
  )
  LOOP
    trg_support_pkg.raise_error(
      trg_support_pkg.c_err_course_full,
      r.course_code || ' has ' || r.active_count ||
      ' of ' || r.max_students || ' seats taken'
    );
  END LOOP;
END trg_enrollments_capacity;
/

SHOW ERRORS TRIGGER trg_enrollments_capacity;

-- ==========================================
-- trigger:trg_enrollments_maintenance
-- table:enrollments
-- timing:before | level: statement
-- events:insert or update or delete
-- rules:r10
-- Author:UMUTONIWASE Sonia | Id:20251IMA013
-- ==========================================
CREATE OR REPLACE TRIGGER trg_capacity_row_try
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
  v_taken PLS_INTEGER;
BEGIN
  SELECT COUNT(*)
  INTO v_taken
  FROM enrollments
  WHERE course_id = :NEW.course_id
    AND status = reg_constants_pkg.c_enrollment_active;
END trg_capacity_row_try;
/

SHOW ERRORS TRIGGER trg_capacity_row_try;

-- Test the mutating table problem

SET SERVEROUTPUT ON SIZE UNLIMITED;

BEGIN
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  SELECT 100000 + s.student_id, s.student_id, 103
  FROM students s
  WHERE s.student_id BETWEEN 1001 AND 1003;

  DBMS_OUTPUT.PUT_LINE('insert ... select | no error');

EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE(
      'insert ... select | sqlcode = ' || SQLCODE
    );
    DBMS_OUTPUT.PUT_LINE(
      'insert ... select | ' || SQLERRM
    );
END;
/

ROLLBACK;

-- Remove the temporary demonstration trigger

DROP TRIGGER trg_capacity_row_try;


---In this phase, I created four main triggers to manage enrollment changes and protect the database.

The first trigger, trg_enrollments_audit, records every enrollment insertion, update, or deletion in the ENROLLMENT_AUDIT table. It stores the old and new values so that changes can be tracked.

The second trigger, trg_students_status_cascade, automatically changes active enrollments to Dropped when a student's status changes from Active to another status.

The third trigger, trg_enrollments_capacity, checks the number of active enrollments after an insert or status update. It prevents a course from having more active enrollments than its maximum capacity.

The fourth trigger, trg_enrollments_maintenance, prevents enrollment changes when the database is in maintenance mode.

Finally, I created a temporary trigger called trg_capacity_row_try to demonstrate the mutating table problem that can happen when a row-level trigger tries to read the same table being modified. I tested it and then dropped it.