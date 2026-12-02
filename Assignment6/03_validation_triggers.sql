-- ==========================================
-- FILE: 03_validation_triggers.sql
-- ==========================================

-- 2.1 Students Validate (R1)
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
  :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
  :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
  
  IF :NEW.email IS NOT NULL THEN
    :NEW.email := LOWER(TRIM(:NEW.email));
    IF INSTR(:NEW.email, '@') = 0 OR INSTR(:NEW.email, '.') = 0 THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student, 'Invalid email format');
    END IF;
  END IF;

  IF :NEW.status IS NULL THEN
    :NEW.status := 'Active';
  ELSIF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student, 'Invalid status');
  END IF;
END;
/

-- 2.2 Enrollments Before Insert (R2, R3, R11)
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
  v_status students.status%TYPE;
  v_gpa students.gpa%TYPE;
  v_code courses.course_code%TYPE;
BEGIN
  IF :NEW.enrollment_date IS NULL THEN
    :NEW.enrollment_date := SYSDATE;
  END IF;
  
  IF :NEW.status IS NULL THEN
    :NEW.status := 'Active';
  END IF;

  SELECT status, NVL(gpa,0) INTO v_status, v_gpa FROM students WHERE student_id = :NEW.student_id;
  IF v_status <> 'Active' THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active);
  END IF;

  SELECT course_code INTO v_code FROM courses WHERE course_id = :NEW.course_id;
  IF v_code LIKE '5%' AND v_gpa < 3.0 THEN
    trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low);
  END IF;
END;
/

-- 2.3 Enrollments Score (R5, R6)
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
  IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
    IF (:NEW.grade <> :OLD.grade OR (:NEW.grade IS NOT NULL AND :OLD.grade IS NULL)) THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change);
    END IF;
  END IF;

  IF :NEW.score IS NOT NULL THEN
    IF :NEW.score < 0 OR :NEW.score > 100 THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score);
    END IF;
    :NEW.score := reg_util_pkg.round_score(:NEW.score);
    :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
  ELSE
    :NEW.grade := NULL;
  END IF;
END;
/

-- 2.4 Courses Protect (R9)
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
  v_count NUMBER;
BEGIN
  IF DELETING THEN
    SELECT COUNT(*) INTO v_count FROM enrollments WHERE course_id = :OLD.course_id;
    IF v_count > 0 THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use);
    END IF;
  ELSIF UPDATING('MAX_STUDENTS') THEN
    SELECT COUNT(*) INTO v_count FROM enrollments WHERE course_id = :OLD.course_id AND status = 'Active';
    IF :NEW.max_students < v_count THEN
      trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low);
    END IF;
  END IF;
END;
/
SHOW ERRORS