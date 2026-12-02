-- =====================================================================
-- INSY 8311 - Assignment 6 - Phase 3
-- Script  : 04_audit_cascade_triggers.sql
-- Purpose : audit (R7), cascade (R8), capacity (R4) and maintenance (R10)
--           triggers, plus the experiment of README question 1
-- Run as  : lecturer user in XEPDB1, after 03_validation_triggers.sql
-- Author  : SINGIZWA Benitha | ID: 27908
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : SINGIZWA Benitha | ID: 27908
-- Purpose : writes one row into ENROLLMENT_AUDIT for every inserted,
--           updated or deleted enrollment: the action (I / U / D) and the
--           old and new status, score and grade. For an INSERT the :OLD
--           values are NULL, for a DELETE the :NEW values are NULL.
-- Note    : AFTER, so the audit row shows the final values that the BEFORE
--           triggers (rounding, derived grade) have produced. User and time
--           come from the column defaults of ENROLLMENT_AUDIT. The audit
--           row is part of the same transaction: if the statement is
--           undone, so is its audit row.
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
  v_action enrollment_audit.action%TYPE;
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
          NVL(:NEW.student_id,    :OLD.student_id),
          NVL(:NEW.course_id,     :OLD.course_id),
          v_action,
          :OLD.status, :NEW.status,
          :OLD.score,  :NEW.score,
          :OLD.grade,  :NEW.grade);
END trg_enrollments_audit;
/

SHOW ERRORS

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN clause)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : SINGIZWA Benitha | ID: 27908
-- Purpose : when a student changes from 'Active' to any other status, all
--           of his or her Active enrollments become 'Dropped'; the number
--           of changed rows is printed with SQL%ROWCOUNT.
-- Note    : the WHEN clause is a SQL condition, it cannot call a package
--           constant, so the literal 'Active' is written there. The UPDATE
--           below changes ENROLLMENTS, not STUDENTS, so it is not a
--           mutating-table problem. It fires the ENROLLMENTS triggers
--           again: trg_enrollments_maintenance (statement),
--           trg_enrollments_audit (row, action U) and
--           trg_enrollments_capacity (statement, UPDATE OF status).
--           trg_enrollments_score does not fire (score and grade are not
--           in the SET list).
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
DECLARE
  c_dropped CONSTANT VARCHAR2(20) := 'Dropped';
  v_changed PLS_INTEGER;
BEGIN
  UPDATE enrollments
  SET    status     = c_dropped
  WHERE  student_id = :NEW.student_id
  AND    status     = reg_constants_pkg.c_enrollment_active;

  v_changed := SQL%ROWCOUNT;

  DBMS_OUTPUT.PUT_LINE('trg_students_status_cascade: student ' || :NEW.student_id
                       || ' is now ' || :NEW.status || ', ' || v_changed
                       || ' enrollment(s) set to ' || c_dropped);
END trg_students_status_cascade;
/

SHOW ERRORS

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : SINGIZWA Benitha | ID: 27908
-- Purpose : after the statement has finished, looks for a course with more
--           Active enrollments than max_students (GROUP BY / HAVING) and
--           raises -20103 naming the course. The error undoes the whole
--           statement.
-- Note    : a statement-level trigger has no :NEW / :OLD and no mutating
--           table restriction, so it may count the rows of ENROLLMENTS.
--           It also sees ALL rows of a multi-row INSERT ... SELECT at once.
--           (See the experiment at the end of this script.)
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
  v_code   courses.course_code%TYPE;
  v_max    courses.max_students%TYPE;
  v_active PLS_INTEGER;
BEGIN
  SELECT c.course_code, c.max_students, COUNT(e.enrollment_id)
  INTO   v_code, v_max, v_active
  FROM   courses c
         JOIN enrollments e
           ON e.course_id = c.course_id
          AND e.status    = reg_constants_pkg.c_enrollment_active
  GROUP  BY c.course_id, c.course_code, c.max_students
  HAVING COUNT(e.enrollment_id) > c.max_students
  ORDER  BY c.course_code
  FETCH FIRST 1 ROW ONLY;

  trg_support_pkg.raise_error(
    trg_support_pkg.c_err_course_full,
    v_code || ' has ' || v_active || ' of ' || v_max || ' seats taken');
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    NULL;                 -- no course is over capacity: nothing to do
END trg_enrollments_capacity;
/

SHOW ERRORS

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : SINGIZWA Benitha | ID: 27908
-- Purpose : while maintenance mode is on, no INSERT, UPDATE or DELETE on
--           ENROLLMENTS is allowed (-20108).
-- Why STATEMENT level: the rule does not depend on any row, it depends only
--           on the switch. A statement-level trigger runs once, before the
--           first row is touched, so the statement is refused at once and
--           nothing is read or changed. A row-level trigger would run for
--           every row (71 times for an UPDATE of 71 rows) to repeat the
--           same test, and it would not run at all for a statement that
--           affects 0 rows.
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
  IF trg_support_pkg.is_maintenance_mode THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode);
  END IF;
END trg_enrollments_maintenance;
/

SHOW ERRORS

SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
WHERE  trigger_name IN ('TRG_ENROLLMENTS_AUDIT', 'TRG_STUDENTS_STATUS_CASCADE',
                        'TRG_ENROLLMENTS_CAPACITY', 'TRG_ENROLLMENTS_MAINTENANCE')
ORDER  BY trigger_name;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('TRG_ENROLLMENTS_AUDIT', 'TRG_STUDENTS_STATUS_CASCADE',
                       'TRG_ENROLLMENTS_CAPACITY', 'TRG_ENROLLMENTS_MAINTENANCE')
ORDER  BY object_name;

-- ---------------------------------------------------------------------
-- README QUESTION 1 - experiment: R4 inside a ROW-level trigger.
-- A temporary trigger (trg_demo_capacity_row) counts the Active enrollments
-- of the course in a BEFORE INSERT row trigger, as trg_enrollments_before_insert
-- would have to do. It is tested with a multi-row INSERT ... SELECT and
-- dropped afterwards. (CREATE / DROP TRIGGER are DDL: nothing is pending
-- at these points, see README question 2.)
-- ---------------------------------------------------------------------
BEGIN
  EXECUTE IMMEDIATE q'[
    CREATE OR REPLACE TRIGGER trg_demo_capacity_row
    BEFORE INSERT ON enrollments
    FOR EACH ROW
    DECLARE
      v_active PLS_INTEGER;
      v_max    courses.max_students%TYPE;
    BEGIN
      SELECT COUNT(*) INTO v_active
      FROM   enrollments                      -- the table being changed
      WHERE  course_id = :NEW.course_id AND status = 'Active';
      SELECT max_students INTO v_max FROM courses WHERE course_id = :NEW.course_id;
      IF v_active >= v_max THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full);
      END IF;
    END;]';
END;
/

-- the INSERT ... SELECT adds two Active students to course 115 in ONE statement
BEGIN
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  SELECT enrollment_seq.NEXTVAL, s.student_id, 115
  FROM   students s
  WHERE  s.status = 'Active'
  AND    NOT EXISTS (SELECT 1 FROM enrollments e
                     WHERE  e.student_id = s.student_id AND e.course_id = 115)
  AND    ROWNUM <= 2;
  DBMS_OUTPUT.PUT_LINE('Row-level capacity check: no error (rows inserted: ' || SQL%ROWCOUNT || ')');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('Row-level capacity check: ' || SQLCODE);
    DBMS_OUTPUT.PUT_LINE(SQLERRM);
END;
/

ROLLBACK;

BEGIN EXECUTE IMMEDIATE 'DROP TRIGGER trg_demo_capacity_row';
EXCEPTION WHEN OTHERS THEN NULL; END;
/

-- The same statement with the real statement-level trigger: course 115 is
-- made full first (max_students = its Active enrollments), then the two
-- rows are inserted: the statement trigger sees both rows and raises -20103.
DECLARE
  v_active PLS_INTEGER;
  v_rows   PLS_INTEGER;
BEGIN
  SELECT COUNT(*) INTO v_active
  FROM   enrollments WHERE course_id = 115 AND status = 'Active';
  UPDATE courses SET max_students = v_active WHERE course_id = 115;

  SELECT COUNT(*) INTO v_rows FROM enrollments WHERE course_id = 115;
  DBMS_OUTPUT.PUT_LINE('Course 115 full: ' || v_active || ' of ' || v_active
                       || ' seats, ' || v_rows || ' enrollment rows');
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    SELECT enrollment_seq.NEXTVAL, s.student_id, 115
    FROM   students s
    WHERE  s.status = 'Active'
    AND    NOT EXISTS (SELECT 1 FROM enrollments e
                       WHERE  e.student_id = s.student_id AND e.course_id = 115)
    AND    ROWNUM <= 2;
    DBMS_OUTPUT.PUT_LINE('Statement trigger: FAIL, no error');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('Statement trigger: ' || SQLCODE);
      DBMS_OUTPUT.PUT_LINE(SQLERRM);
  END;

  SELECT COUNT(*) INTO v_rows FROM enrollments WHERE course_id = 115;
  DBMS_OUTPUT.PUT_LINE('Enrollment rows of course 115 after the error: ' || v_rows
                       || ' (the statement was undone)');
  ROLLBACK;
END;
/

-- ---------------------------------------------------------------------
-- Tests of Phase 3 (rolled back at the end, nothing is committed)
-- ---------------------------------------------------------------------

-- 3.1 audit: I, U and D rows with old and new values
DECLARE
  v_id enrollments.enrollment_id%TYPE;
BEGIN
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  VALUES (enrollment_seq.NEXTVAL, 1010, 103)
  RETURNING enrollment_id INTO v_id;

  UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_id;
  DELETE FROM enrollments WHERE enrollment_id = v_id;

  FOR r IN (SELECT audit_id, action, old_status, new_status, old_score, new_score,
                   old_grade, new_grade, changed_by
            FROM   enrollment_audit
            WHERE  enrollment_id = v_id
            ORDER  BY audit_id)
  LOOP
    DBMS_OUTPUT.PUT_LINE(r.audit_id || ' ' || r.action
      || ' status ' || NVL(r.old_status, '-') || ' -> ' || NVL(r.new_status, '-')
      || ' | score ' || NVL(TO_CHAR(r.old_score), '-') || ' -> ' || NVL(TO_CHAR(r.new_score), '-')
      || ' | grade ' || NVL(r.old_grade, '-') || ' -> ' || NVL(r.new_grade, '-')
      || ' | by ' || r.changed_by);
  END LOOP;
  ROLLBACK;
END;
/

-- 3.2 cascade: student 1049 is suspended, the Active enrollment is dropped
DECLARE
  v_before PLS_INTEGER;
  v_after  PLS_INTEGER;
BEGIN
  SELECT COUNT(*) INTO v_before FROM enrollments
  WHERE  student_id = 1049 AND status = 'Active';

  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;

  SELECT COUNT(*) INTO v_after FROM enrollments
  WHERE  student_id = 1049 AND status = 'Active';
  DBMS_OUTPUT.PUT_LINE('3.2 Active enrollments of 1049: before ' || v_before
                       || ', after ' || v_after);

  -- Suspended -> Inactive: the WHEN clause is false, the body does not run
  UPDATE students SET status = 'Inactive' WHERE student_id = 1049;
  DBMS_OUTPUT.PUT_LINE('3.2 Suspended -> Inactive: no cascade message above this line');
  ROLLBACK;
END;
/

-- 3.3 capacity: made full, one more Active enrollment is refused
DECLARE
  v_active PLS_INTEGER;
BEGIN
  SELECT COUNT(*) INTO v_active FROM enrollments
  WHERE  course_id = 115 AND status = 'Active';
  UPDATE courses SET max_students = v_active WHERE course_id = 115;
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1020, 115);
    DBMS_OUTPUT.PUT_LINE('3.3 FAIL: no error');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('3.3 ' || SQLCODE || ' ' || SQLERRM);
  END;
  ROLLBACK;
END;
/

-- 3.4 maintenance mode: all three statement types are refused
BEGIN
  trg_support_pkg.set_maintenance_mode(TRUE);
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1010, 103);
    DBMS_OUTPUT.PUT_LINE('3.4 INSERT: FAIL, no error');
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('3.4 INSERT: ' || SQLCODE || ' ' || SQLERRM);
  END;
  BEGIN
    UPDATE enrollments SET score = score WHERE enrollment_id = 1;
    DBMS_OUTPUT.PUT_LINE('3.4 UPDATE: FAIL, no error');
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('3.4 UPDATE: ' || SQLCODE || ' ' || SQLERRM);
  END;
  BEGIN
    DELETE FROM enrollments WHERE enrollment_id = 75;
    DBMS_OUTPUT.PUT_LINE('3.4 DELETE: FAIL, no error');
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('3.4 DELETE: ' || SQLCODE || ' ' || SQLERRM);
  END;
  trg_support_pkg.set_maintenance_mode(FALSE);
  ROLLBACK;
EXCEPTION
  WHEN OTHERS THEN
    trg_support_pkg.set_maintenance_mode(FALSE);
    RAISE;
END;
/
