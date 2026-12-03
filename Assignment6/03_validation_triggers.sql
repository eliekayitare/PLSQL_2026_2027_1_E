-- ============================================================
-- SCRIPT  : 03_validation_triggers.sql
-- Phase   : 2 (Row-level validation triggers, BEFORE)
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================================

-- ============================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
  v_at PLS_INTEGER;
BEGIN
  -- Clean names and e-mail
  :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
  :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
  :NEW.email      := LOWER(TRIM(:NEW.email));

  -- Missing status becomes 'Active'
  IF :NEW.status IS NULL THEN
    :NEW.status := 'Active';
  END IF;

  -- E-mail must contain '@' and a '.' after it
  IF :NEW.email IS NOT NULL THEN
    v_at := INSTR(:NEW.email, '@');
    IF v_at < 2 OR INSTR(:NEW.email, '.', v_at + 2) = 0 THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                  'invalid e-mail ' || :NEW.email);
    END IF;
  END IF;

  -- Status must be one of the allowed values
  IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                'invalid status ' || :NEW.status);
  END IF;
END trg_students_validate;
/

SHOW ERRORS TRIGGER trg_students_validate








-- ============================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
  c_min_gpa      CONSTANT NUMBER := 3.0;   -- R11: minimum GPA for 500-level
  v_found        BOOLEAN := TRUE;
  v_stud_status  students.status%TYPE;
  v_gpa          students.gpa%TYPE;
  v_course_code  courses.course_code%TYPE;
  v_level        PLS_INTEGER;
BEGIN
  -- R2: default date and status
  IF :NEW.enrollment_date IS NULL THEN
    :NEW.enrollment_date := TRUNC(SYSDATE);
  END IF;
  IF :NEW.status IS NULL THEN
    :NEW.status := 'Active';
  END IF;

  -- Look up the student (unknown students are rejected by the foreign key)
  BEGIN
    SELECT status, gpa
    INTO   v_stud_status, v_gpa
    FROM   students
    WHERE  student_id = :NEW.student_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      v_found := FALSE;
  END;

  IF v_found THEN
    -- R3: only Active students may enroll
    IF NVL(v_stud_status, '?') <> 'Active' THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
        'student ' || :NEW.student_id || ' is ' || NVL(v_stud_status, 'NULL'));
    END IF;

    -- R11: 500-level courses need GPA >= 3.0
    BEGIN
      SELECT course_code INTO v_course_code
      FROM   courses
      WHERE  course_id = :NEW.course_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        v_course_code := NULL;   -- unknown course: rejected by the foreign key
    END;

    v_level := TO_NUMBER(REGEXP_SUBSTR(v_course_code, '[0-9]+'));
    IF v_level BETWEEN 500 AND 599 AND NVL(v_gpa, 0) < c_min_gpa THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
        v_course_code || ' needs GPA >= ' || c_min_gpa || ', student has ' ||
        NVL(TO_CHAR(v_gpa), 'NULL'));
    END IF;
  END IF;
END trg_enrollments_before_insert;
/

SHOW ERRORS TRIGGER trg_enrollments_before_insert








-- ============================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
  v_total  PLS_INTEGER;
  v_active PLS_INTEGER;
BEGIN
  IF DELETING THEN
    -- A course that still has enrollments cannot be deleted
    SELECT COUNT(*) INTO v_total
    FROM   enrollments
    WHERE  course_id = :OLD.course_id;

    IF v_total > 0 THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
        :OLD.course_code || ' still has ' || v_total || ' enrollment(s)');
    END IF;

  ELSIF UPDATING('MAX_STUDENTS') THEN
    -- max_students cannot go below the current number of Active enrollments
    SELECT COUNT(*) INTO v_active
    FROM   enrollments
    WHERE  course_id = :OLD.course_id
    AND    status = 'Active';

    IF :NEW.max_students < v_active THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
        :OLD.course_code || ' has ' || v_active || ' Active enrollment(s), ' ||
        'max_students cannot be ' || :NEW.max_students);
    END IF;
  END IF;
END trg_courses_protect;
/

SHOW ERRORS TRIGGER trg_courses_protect



-- ============================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
  -- R6: the grade cannot be changed on its own, only through the score
  IF UPDATING('GRADE') AND NOT UPDATING('SCORE')
     AND NVL(:NEW.grade, '~') <> NVL(:OLD.grade, '~') THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
      'enrollment ' || :OLD.enrollment_id || ': change the score, not the grade');
  END IF;

  -- R5: score must be between 0 and 100
  IF :NEW.score IS NOT NULL AND (:NEW.score < 0 OR :NEW.score > 100) THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
      'score ' || :NEW.score || ' is not between 0 and 100');
  END IF;

  -- R5: round the score and always derive the grade from it
  IF INSERTING OR UPDATING('SCORE') OR UPDATING('GRADE') THEN
    :NEW.score := reg_util_pkg.round_score(:NEW.score);
    :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
  END IF;
END trg_enrollments_score;
/

SHOW ERRORS TRIGGER trg_enrollments_score