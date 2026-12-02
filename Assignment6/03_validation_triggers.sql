-- ===========================================
-- SCRIPT  : 03_validation_triggers.sql
-- Purpose : Phase 2 - row-level BEFORE validation triggers
-- Author  : Keza Uluat Kendra | ID: 29083
-- ===========================================
SET SERVEROUTPUT ON

-- ===========================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Keza Uluat Kendra | ID: 29083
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
  :NEW.status     := NVL(TRIM(:NEW.status), reg_constants_pkg.c_status_active);

  IF :NEW.email IS NOT NULL THEN
    v_at := INSTR(:NEW.email, '@');
    IF v_at < 2 OR INSTR(:NEW.email, '.', v_at + 2) = 0 OR SUBSTR(:NEW.email, -1) = '.' THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                  'e-mail ''' || :NEW.email || ''' needs an @ and a . after it');
    END IF;
  END IF;

  IF :NEW.status NOT IN (reg_constants_pkg.c_status_active,
                         trg_support_pkg.c_status_inactive,
                         trg_support_pkg.c_status_suspended,
                         trg_support_pkg.c_status_graduated) THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                'status ''' || :NEW.status || ''' is not allowed');
  END IF;
END trg_students_validate;
/

SHOW ERRORS TRIGGER trg_students_validate

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Keza Uluat Kendra | ID: 29083
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
  v_status students.status%TYPE;
  v_gpa    students.gpa%TYPE;
  v_code   courses.course_code%TYPE;
  v_level  NUMBER;
BEGIN
  :NEW.enrollment_date := NVL(:NEW.enrollment_date, TRUNC(SYSDATE));
  :NEW.status          := NVL(:NEW.status, reg_constants_pkg.c_status_active);

  SELECT status, gpa INTO v_status, v_gpa
  FROM students
  WHERE student_id = :NEW.student_id;

  SELECT course_code INTO v_code
  FROM courses
  WHERE course_id = :NEW.course_id;

  IF NVL(v_status, '-') <> reg_constants_pkg.c_status_active THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
                                'student ' || :NEW.student_id || ' is ' || NVL(v_status, 'without status'));
  END IF;

  v_level := TO_NUMBER(REGEXP_SUBSTR(v_code, '[0-9]+'));
  IF v_level BETWEEN reg_constants_pkg.c_level_500_min AND reg_constants_pkg.c_level_500_max
     AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
                                'student ' || :NEW.student_id || ' has GPA ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'none') ||
                                ', ' || v_code || ' needs ' || TO_CHAR(reg_constants_pkg.c_min_gpa_500, 'FM0.0'));
  END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    NULL;
END trg_enrollments_before_insert;
/

SHOW ERRORS TRIGGER trg_enrollments_before_insert

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Keza Uluat Kendra | ID: 29083
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
FOLLOWS trg_enrollments_before_insert
BEGIN
  IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
                                'enrollment ' || :OLD.enrollment_id || ' grade ' || NVL(:OLD.grade, 'NULL') ||
                                ' -> ' || NVL(:NEW.grade, 'NULL') || ' without a new score');
  END IF;

  IF :NEW.score < reg_constants_pkg.c_score_min OR :NEW.score > reg_constants_pkg.c_score_max THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
                                'score ' || :NEW.score || ' must be between ' || reg_constants_pkg.c_score_min ||
                                ' and ' || reg_constants_pkg.c_score_max);
  END IF;

  :NEW.score := reg_util_pkg.round_score(:NEW.score);
  :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
END trg_enrollments_score;
/

SHOW ERRORS TRIGGER trg_enrollments_score

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Keza Uluat Kendra | ID: 29083
-- ===========================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
  v_count NUMBER;
BEGIN
  IF DELETING THEN
    SELECT COUNT(*) INTO v_count
    FROM enrollments
    WHERE course_id = :OLD.course_id;

    IF v_count > 0 THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
                                  :OLD.course_code || ' still has ' || v_count || ' enrollment(s)');
    END IF;
  ELSIF UPDATING('MAX_STUDENTS') THEN
    SELECT COUNT(*) INTO v_count
    FROM enrollments
    WHERE course_id = :NEW.course_id
      AND status = reg_constants_pkg.c_status_active;

    IF :NEW.max_students < v_count THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
                                  :NEW.course_code || ' has ' || v_count || ' Active enrollments, max_students ' ||
                                  :NEW.max_students || ' is too low');
    END IF;
  END IF;
END trg_courses_protect;
/

SHOW ERRORS TRIGGER trg_courses_protect

SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM user_triggers
WHERE trigger_name IN ('TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
                       'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT')
ORDER BY table_name, trigger_name;

SELECT object_name, status FROM user_objects
WHERE object_type = 'TRIGGER'
  AND object_name IN ('TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
                      'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT');
