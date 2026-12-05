-- ===========================================================
-- Script : 03_validation_triggers.sql (Project 6 - Phase 2)
-- Purpose: BEFORE row-level validation triggers (R1, R2, R3,
--          R5, R6, R9, R11)
-- Author : Barahira Shimwa Organ | ID: 28993
-- ===========================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ===========================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Barahira Shimwa Organ | ID: 28993
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
  v_at PLS_INTEGER;
BEGIN
  :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
  :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
  :NEW.email      := LOWER(TRIM(:NEW.email));
  IF :NEW.status IS NULL THEN
    :NEW.status := reg_constants_pkg.c_status_active;
  END IF;
  v_at := INSTR(:NEW.email, '@');
  IF v_at = 0 OR INSTR(:NEW.email, '.', v_at + 1) = 0 THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                'e-mail ''' || :NEW.email || ''' is not valid');
  END IF;
  IF :NEW.status NOT IN (reg_constants_pkg.c_status_active,
                         'Inactive', 'Suspended', 'Graduated') THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                'status ''' || :NEW.status || ''' is not allowed');
  END IF;
END trg_students_validate;
/

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Barahira Shimwa Organ | ID: 28993
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
  v_status students.status%TYPE;
  v_gpa    students.gpa%TYPE;
  v_code   courses.course_code%TYPE;
BEGIN
  IF :NEW.enrollment_date IS NULL THEN
    :NEW.enrollment_date := TRUNC(SYSDATE);
  END IF;
  IF :NEW.status IS NULL THEN
    :NEW.status := reg_constants_pkg.c_status_active;
  END IF;
  SELECT status, gpa INTO v_status, v_gpa
    FROM students WHERE student_id = :NEW.student_id;
  SELECT course_code INTO v_code
    FROM courses WHERE course_id = :NEW.course_id;
  IF NVL(v_status, 'x') <> reg_constants_pkg.c_status_active THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
      'student ' || :NEW.student_id || ' is ' || NVL(v_status, 'without status'));
  END IF;
  IF TO_NUMBER(SUBSTR(REGEXP_SUBSTR(v_code, '[0-9]+'), 1, 1))
       >= reg_constants_pkg.c_restricted_level
     AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
      'student ' || :NEW.student_id || ' has GPA ' || NVL(TO_CHAR(v_gpa), 'none')
      || ', ' || v_code || ' needs ' || reg_constants_pkg.c_min_gpa_500);
  END IF;
END trg_enrollments_before_insert;
/

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Barahira Shimwa Organ | ID: 28993
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
  IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
      'enrollment ' || :OLD.enrollment_id || ' - update the score instead');
  END IF;
  IF :NEW.score IS NOT NULL
     AND (:NEW.score < reg_constants_pkg.c_score_min
          OR :NEW.score > reg_constants_pkg.c_score_max) THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
      :NEW.score || ' is outside ' || reg_constants_pkg.c_score_min
      || '-' || reg_constants_pkg.c_score_max);
  END IF;
  :NEW.score := reg_util_pkg.round_score(:NEW.score);
  :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
END trg_enrollments_score;
/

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
COLUMN trigger_name FORMAT A30
COLUMN table_name   FORMAT A12

SELECT trigger_name, table_name, status
  FROM user_triggers
 ORDER BY table_name, trigger_name;

SELECT name, line, text FROM user_errors WHERE type = 'TRIGGER';