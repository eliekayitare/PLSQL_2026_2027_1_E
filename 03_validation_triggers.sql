-- Assignment 6 2.1
--Phase 2: Row-level validation triggers (BEFORE)
-- Author : [kayitesi costah] | ID: [20251SEN112]

-- ==============================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : [kayitesi costah] | ID: [20251SEN112]
-- ===============================================
SET SERVEROUTPUT ON;
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
  v_at PLS_INTEGER;
BEGIN
  :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
  :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
  :NEW.email      := LOWER(TRIM(:NEW.email));
  :NEW.status     := NVL(TRIM(:NEW.status), 'Active');

  v_at := INSTR(:NEW.email, '@');
  IF :NEW.email IS NULL OR v_at < 2 OR INSTR(:NEW.email, '.', v_at + 2) = 0 THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                'Invalid e-mail: ' || :NEW.email);
  END IF;

  IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                'Invalid status: ' || :NEW.status);
  END IF;
END trg_students_validate;
/

2.2
-- =================================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : [kayitesi costah] | ID: [20251SEN112]
-- =================================================
SET SERVEROUTPUT ON;
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
  c_min_gpa     CONSTANT NUMBER := 3.0;
  c_grad_level  CONSTANT CHAR(1) := '5';   -- first digit of 500-level codes
  v_status      students.status%TYPE;
  v_gpa         students.gpa%TYPE;
  v_course_code courses.course_code%TYPE;
BEGIN
  :NEW.enrollment_date := NVL(:NEW.enrollment_date, SYSDATE);   -- R2
  :NEW.status          := NVL(:NEW.status, 'Active');           -- R2

  BEGIN
    SELECT status, gpa INTO v_status, v_gpa
    FROM   students WHERE student_id = :NEW.student_id;
    SELECT course_code INTO v_course_code
    FROM   courses  WHERE course_id  = :NEW.course_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN;   -- the foreign keys report unknown student/course
  END;

  IF v_status <> 'Active' THEN                                   -- R3
    trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
                                'Student ' || :NEW.student_id || ' is ' || v_status);
  END IF;

  IF SUBSTR(REGEXP_SUBSTR(v_course_code, '[0-9]+'), 1, 1) = c_grad_level   -- R11
     AND v_gpa < c_min_gpa THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
                                v_course_code || ' needs GPA ' || c_min_gpa || ', student has ' || v_gpa);
  END IF;
END trg_enrollments_before_insert;
/

2.3
-- ================================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : [kayitesi costah] | ID: [20251SEN112]
-- ================================================
SET SERVEROUTPUT ON;
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
  -- R6: grade may only change through the score
  IF UPDATING('GRADE') AND NOT UPDATING('SCORE')
     AND NVL(:NEW.grade, '~') <> NVL(:OLD.grade, '~') THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
                                'Enrollment ' || :OLD.enrollment_id);
  END IF;

  IF :NEW.score IS NULL THEN
    :NEW.grade := NULL;                                            -- R5
  ELSE
    IF :NEW.score < 0 OR :NEW.score > 100 THEN                     -- R5
      trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
                                  'Score ' || :NEW.score || ' is outside 0 to 100');
    END IF;
    :NEW.score := reg_util_pkg.round_score(:NEW.score);
    :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
  END IF;
END trg_enrollments_score;
/

2.4
-- ================================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : [kayitesi costah] | ID: [20251SEN112]
-- ================================================
SET SERVEROUTPUT ON;
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
  v_count PLS_INTEGER;
BEGIN
  IF DELETING THEN
    SELECT COUNT(*) INTO v_count FROM enrollments WHERE course_id = :OLD.course_id;
    IF v_count > 0 THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
                                  :OLD.course_code || ' has ' || v_count || ' enrollment(s)');
    END IF;
  ELSIF UPDATING THEN
    SELECT COUNT(*) INTO v_count FROM enrollments
    WHERE  course_id = :OLD.course_id AND status = 'Active';
    IF :NEW.max_students < v_count THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
                                  :OLD.course_code || ' has ' || v_count || ' Active, new max is ' || :NEW.max_students);
    END IF;
  END IF;
END trg_courses_protect;
/

SHOW ERRORS