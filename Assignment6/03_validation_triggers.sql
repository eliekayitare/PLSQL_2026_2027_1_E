--------------------------------------------------------------------------------
-- SCRIPT: 03_validation_triggers.sql
-- PURPOSE: Phase 2 - BEFORE row-level validation triggers (R1, R2, R3, R5, R6, R9, R11).
-- AUTHOR: Jean D'Amour Ndagijimana | ID: 20251SEN017
--------------------------------------------------------------------------------

SET SERVEROUTPUT ON;

-- =============================================================================
-- TRIGGER: trg_students_validate
-- Table  : STUDENTS
-- Timing : BEFORE | Level: ROW
-- Events : INSERT OR UPDATE
-- Rules  : R1[cite: 20, 22]
-- Author : Jean D'Amour Ndagijimana | ID: 20251SEN017
-- =============================================================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
v_at_pos PLS_INTEGER;
v_dot_pos PLS_INTEGER;
BEGIN
:NEW.first_name := INITCAP(TRIM(:NEW.first_name));
:NEW.last_name := INITCAP(TRIM(:NEW.last_name));
:NEW.email := LOWER(TRIM(:NEW.email));

IF :NEW.status IS NULL THEN
:NEW.status := 'Active';
END IF;

v_at_pos  := INSTR(:NEW.email, '@');
v_dot_pos := INSTR(:NEW.email, '.', v_at_pos + 1);

IF :NEW.email IS NULL OR v_at_pos <= 1 OR v_dot_pos <= v_at_pos + 1 OR v_dot_pos = LENGTH(:NEW.email) THEN
rg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student, 'Invalid email format: ' || :NEW.email);
END IF;

IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student, 'Invalid status: ' || :NEW.status);
END IF;
END trg_students_validate;
/

-- =============================================================================
-- TRIGGER: trg_enrollments_before_insert
-- Table  : ENROLLMENTS
-- Timing : BEFORE | Level: ROW
-- Events : INSERT
-- Rules  : R2, R3, R11[cite: 20, 22]
-- Author : Jean D'Amour Ndagijimana | ID: 20251SEN017
-- =============================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
v_status students.status%TYPE;
v_gpa students.gpa%TYPE;
v_course_code courses.course_code%TYPE;
BEGIN
IF :NEW.enrollment_date IS NULL THEN
:NEW.enrollment_date := TRUNC(SYSDATE);
END IF;

IF :NEW.status IS NULL THEN
:NEW.status := 'Active';
END IF;

SELECT status, gpa INTO v_status, v_gpa FROM students WHERE student_id = :NEW.student_id;
SELECT course_code INTO v_course_code FROM courses WHERE course_id = :NEW.course_id;

IF v_status <> 'Active' THEN
trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,'Student ' || :NEW.student_id || ' has status ' || v_status);
END IF;
IF REGEXP_SUBSTR(v_course_code, '[0-9]') = '5' AND NVL(v_gpa, 0) < 3.0 THEN
trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,'Student GPA ' || NVL(TO_CHAR(v_gpa), '0') || ' is below 3.0 for ' || v_course_code);
END IF;
END trg_enrollments_before_insert;
/

-- =============================================================================
-- TRIGGER: trg_enrollments_score
-- Table  : ENROLLMENTS
-- Timing : BEFORE | Level: ROW
-- Events : INSERT OR UPDATE OF score, grade
-- Rules  : R5, R6[cite: 20, 22, 23]
-- Author : Jean D'Amour Ndagijimana | ID: 20251SEN017
-- =============================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,'Attempted to modify grade directly on enrollment ' || :NEW.enrollment_id);
END IF;

IF :NEW.score IS NULL THEN
:NEW.grade := NULL;
ELSE
IF :NEW.score < 0 OR :NEW.score > 100 THEN
trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,'Score ' || :NEW.score || ' is outside valid range 0-100');
END IF;

:NEW.score := reg_util_pkg.round_score(:NEW.score);
:NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
END IF;
END trg_enrollments_score;
/

-- =============================================================================
-- TRIGGER: trg_courses_protect
-- Table  : COURSES
-- Timing : BEFORE | Level: ROW
-- Events : DELETE OR UPDATE OF max_students
-- Rules  : R9[cite: 20, 23]
-- Author : Jean D'Amour Ndagijimana | ID: 20251SEN017
-- =============================================================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
v_total_enrollments  NUMBER;
v_active_enrollments NUMBER;
BEGIN
IF DELETING THEN
SELECT COUNT(*) INTO v_total_enrollments FROM enrollments WHERE course_id = :OLD.course_id;

IF v_total_enrollments > 0 THEN
trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,'Course ' || :OLD.course_code || ' still has ' || v_total_enrollments || ' enrollment(s)');
END IF;
ELSIF UPDATING('MAX_STUDENTS') THEN
SELECT COUNT(*) INTO v_active_enrollments FROM enrollments WHERE course_id = :OLD.course_id AND status = 'Active';

IF :NEW.max_students < v_active_enrollments THEN
trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,'Cannot set max_students to ' || :NEW.max_students || ' when ' || v_active_enrollments || ' active students are enrolled');
END IF;
END IF;
END trg_courses_protect;
/