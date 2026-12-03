-- =========================================================================
-- SCRIPT: 03_validation_triggers.sql
-- Phase 2: Row-Level Validation Triggers (BEFORE / ROW)
-- Author: Patrick NIYONKURU | ID: 20251SEN018
-- =========================================================================

-- =========================================================================
-- TRIGGER: trg_students_validate
-- Table  : STUDENTS
-- Timing : BEFORE | Level: ROW
-- Events : INSERT OR UPDATE
-- Rules  : R1
-- =========================================================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN

:NEW.first_name := INITCAP(TRIM(:NEW.first_name));
:NEW.last_name  := INITCAP(TRIM(:NEW.last_name));


:NEW.email := LOWER(TRIM(:NEW.email));

-- Validate email format (must contain '@' and '.' after '@')
IF :NEW.email NOT LIKE '%@%.%' THEN
trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student, 'Email format invalid: ' || :NEW.email);
END IF;

    -- Default missing status to 'Active'
IF :NEW.status IS NULL THEN
:NEW.status := 'Active';
ELSE
:NEW.status := INITCAP(TRIM(:NEW.status));
IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student, 'Invalid status: ' || :NEW.status);
END IF;
END IF;
END trg_students_validate;
/


-- =========================================================================
-- TRIGGER: trg_enrollments_before_insert
-- Table  : ENROLLMENTS
-- Timing : BEFORE | Level: ROW
-- Events : INSERT
-- Rules  : R2, R3, R11
-- =========================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
v_status students.status%TYPE;
v_gpa students.gpa%TYPE;
v_ccode courses.course_code%TYPE;
BEGIN
-- R2: Default enrollment date and status if missing
IF :NEW.enrollment_date IS NULL THEN
:NEW.enrollment_date := SYSDATE;
END IF;
IF :NEW.status IS NULL THEN
:NEW.status := 'Active';
END IF;

-- Fetch student status and GPA
BEGIN
SELECT status, gpa INTO v_status, v_gpa FROM students WHERE student_id = :NEW.student_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN
NULL; -- Foreign key constraint handles non-existent students
END;

-- R3: Student must be Active
IF v_status <> 'Active' THEN
trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active, 'Student ID ' || :NEW.student_id || ' status is ' || v_status);
END IF;

-- Fetch course code
BEGIN
SELECT course_code INTO v_ccode FROM courses WHERE course_id = :NEW.course_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN
NULL;
END;

-- R11: 500-level course requires GPA >= 3.0
IF REGEXP_LIKE(v_ccode, '^[A-Za-z]+5[0-9]{2}$') THEN
IF NVL(v_gpa, 0) < 3.00 THEN
trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low, 'Course ' || v_ccode || ' requires GPA >= 3.0 (Student GPA: ' || NVL(TO_CHAR(v_gpa), 'N/A') || ')');
END IF;
END IF;
END trg_enrollments_before_insert;
/


-- =========================================================================
-- TRIGGER: trg_enrollments_score
-- Table  : ENROLLMENTS
-- Timing : BEFORE | Level: ROW
-- Events : INSERT OR UPDATE OF score, grade
-- Rules  : R5, R6
-- =========================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
-- R6: Grade can never be changed on its own without score change
IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
IF NVL(:NEW.grade, 'X') <> NVL(:OLD.grade, 'X') THEN
trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change);
END IF;
END IF;

-- R5: Score validation (0 to 100) and automatic rounding & grade derivation
IF :NEW.score IS NOT NULL THEN
IF :NEW.score < 0 OR :NEW.score > 100 THEN
trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score, TO_CHAR(:NEW.score));
END IF;
:NEW.score := reg_util_pkg.round_score(:NEW.score);
:NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
ELSE
:NEW.grade := NULL;
END IF;
END trg_enrollments_score;
/


-- =========================================================================
-- TRIGGER: trg_courses_protect
-- Table  : COURSES
-- Timing : BEFORE | Level: ROW
-- Events : DELETE OR UPDATE OF max_students
-- Rules  : R9
-- =========================================================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
v_active_cnt NUMBER;
BEGIN
IF DELETING THEN
-- R9: Cannot delete course if active enrollments exist
SELECT COUNT(*) INTO v_active_cnt FROM enrollments WHERE course_id = :OLD.course_id AND status = 'Active';
IF v_active_cnt > 0 THEN
trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use, 'Course ' || :OLD.course_code || ' has ' || v_active_cnt || ' active enrollments.');
END IF;
ELSIF UPDATING('MAX_STUDENTS') THEN
-- R9: max_students cannot be set below current active enrollments
SELECT COUNT(*) INTO v_active_cnt FROM enrollments WHERE course_id = :OLD.course_idAND status = 'Active';
IF :NEW.max_students < v_active_cnt THEN
trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low, 'New max (' || :NEW.max_students || ') is below active enrollment count (' || v_active_cnt || ').');
END IF;
END IF;
END trg_courses_protect;
/