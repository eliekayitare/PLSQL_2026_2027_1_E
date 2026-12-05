-- ===========================================================
-- Script : 03_validation_triggers.sql (Project 6 - Phase 2)
-- Purpose: BEFORE row-level validation triggers (R1, R2, R3,
--          R5, R6, R9, R11)
-- Author : Barahira Shimwa Organ | ID: 28993
-- ===========================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Barahira Shimwa Organ | ID: 28993
-- ===========================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
  v_count NUMBER;
BEGIN
  IF DELETING THEN
    SELECT COUNT(*) INTO v_count
      FROM enrollments WHERE course_id = :OLD.course_id;
    IF v_count > 0 THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
        :OLD.course_code || ' has ' || v_count || ' enrollment(s)');
    END IF;
  ELSIF UPDATING THEN
    SELECT COUNT(*) INTO v_count
      FROM enrollments
     WHERE course_id = :NEW.course_id
       AND status = reg_constants_pkg.c_status_active;
    IF :NEW.max_students < v_count THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
        :NEW.course_code || ' has ' || v_count
        || ' Active enrollments, new max_students is ' || :NEW.max_students);
    END IF;
  END IF;
END trg_courses_protect;
/

-- ---------- Compile check ----------
SELECT trigger_name, table_name, status
  FROM user_triggers
 ORDER BY table_name, trigger_name;

SELECT name, line, text FROM user_errors WHERE type = 'TRIGGER';