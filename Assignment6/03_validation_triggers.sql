-- ===========================================
-- Phase 2 : BEFORE row-level validation triggers
-- Author  : [Your Name] | ID: [Your ID]
-- ASSUMED COLUMNS: students(student_id, first_name, last_name, email, status, gpa)
--                  courses(course_id, course_code, max_students)
--                  enrollments(enrollment_id, student_id, course_id,
--                              enrollment_date, status, score, grade)
-- Change names if your schema differs.
-- ===========================================

-- ===========================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : [Your Name] | ID: [Your ID]
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
  :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
  :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
  :NEW.email      := LOWER(TRIM(:NEW.email));

  IF :NEW.status IS NULL THEN
    :NEW.status := 'Active';
  END IF;

  IF :NEW.email IS NULL
     OR INSTR(:NEW.email, '@') < 2
     OR INSTR(:NEW.email, '.', INSTR(:NEW.email, '@')) = 0 THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                'invalid e-mail ' || :NEW.email);
  END IF;

  IF :NEW.status NOT IN ('Active','Inactive','Suspended','Graduated') THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                'invalid status ' || :NEW.status);
  END IF;
END trg_students_validate;
/

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : [Your Name] | ID: [Your ID]
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
  c_min_gpa_500 CONSTANT NUMBER := 3.0;
  v_status students.status%TYPE;
  v_gpa    students.gpa%TYPE;
  v_code   courses.course_code%TYPE;
  v_level  NUMBER;
BEGIN
  -- R2 defaults
  IF :NEW.enrollment_date IS NULL THEN :NEW.enrollment_date := SYSDATE; END IF;
  IF :NEW.status          IS NULL THEN :NEW.status := 'Active';         END IF;

  SELECT status, gpa INTO v_status, v_gpa
  FROM   students WHERE student_id = :NEW.student_id;
  SELECT course_code INTO v_code
  FROM   courses  WHERE course_id  = :NEW.course_id;

  -- R3
  IF v_status <> 'Active' THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
                                'student ' || :NEW.student_id || ' is ' || v_status);
  END IF;

  -- R11 (500-level = number in the code between 500 and 599)
  v_level := TO_NUMBER(REGEXP_SUBSTR(v_code, '[0-9]+'));
  IF v_level >= 500 AND v_level < 600 AND NVL(v_gpa, 0) < c_min_gpa_500 THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
                                v_code || ' needs GPA >= ' || c_min_gpa_500 ||
                                ', student has ' || NVL(TO_CHAR(v_gpa), 'none'));
  END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    NULL;   -- unknown student/course: the foreign keys report it
END trg_enrollments_before_insert;
/

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : [Your Name] | ID: [Your ID]
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
  -- R6: grade touched but score not touched
  IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
                                'enrollment ' || :OLD.enrollment_id);
  END IF;

  -- R5: range check
  IF :NEW.score IS NOT NULL AND (:NEW.score < 0 OR :NEW.score > 100) THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
                                'score ' || :NEW.score || ' is not between 0 and 100');
  END IF;

  -- R5: round and derive grade
  IF :NEW.score IS NULL THEN
    :NEW.grade := NULL;
  ELSE
    :NEW.score := reg_util_pkg.round_score(:NEW.score);
    :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
  END IF;
END trg_enrollments_score;
/

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : [Your Name] | ID: [Your ID]
-- ===========================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
  v_count NUMBER;
BEGIN
  IF DELETING THEN
    SELECT COUNT(*) INTO v_count FROM enrollments WHERE course_id = :OLD.course_id;
    IF v_count > 0 THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
                                  :OLD.course_code || ' has ' || v_count || ' enrollments');
    END IF;
  ELSIF UPDATING THEN
    SELECT COUNT(*) INTO v_count FROM enrollments
    WHERE  course_id = :NEW.course_id AND status = 'Active';
    IF :NEW.max_students < v_count THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
                                  :NEW.course_code || ' has ' || v_count ||
                                  ' Active enrollments, new max is ' || :NEW.max_students);
    END IF;
  END IF;
END trg_courses_protect;
/
