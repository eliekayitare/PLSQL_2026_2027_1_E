-- ===========================================
-- FILE    : 03_validation_triggers.sql
-- PHASE   : Phase 2 - Row-Level Validation Triggers (BEFORE)
-- RULES   : R1, R2, R3, R5, R6, R9, R11
-- Author  : MUHIRE Daddy | ID: 29637
-- ===========================================

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
-- ===========================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : MUHIRE Daddy | ID: 29637
-- ===========================================
DECLARE
    v_at_pos  PLS_INTEGER;
    v_dot_pos PLS_INTEGER;
BEGIN
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));

    IF :NEW.first_name IS NULL OR :NEW.last_name IS NULL THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'First and last names are required'
        );
    END IF;

    IF :NEW.email IS NULL THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Email is required'
        );
    END IF;

    :NEW.email := LOWER(TRIM(:NEW.email));
    v_at_pos  := INSTR(:NEW.email, '@');
    v_dot_pos := INSTR(:NEW.email, '.', v_at_pos + 1);

    IF v_at_pos = 0 OR v_dot_pos = 0 OR INSTR(:NEW.email, ' ') > 0 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid email format: ' || :NEW.email
        );
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student status: ' || :NEW.status
        );
    END IF;
END trg_students_validate;
/

CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : MUHIRE Daddy | ID: 29637
-- ===========================================
DECLARE
    v_status      students.status%TYPE;
    v_gpa         students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_num_part    VARCHAR2(30);
BEGIN
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := TRUNC(SYSDATE);
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    SELECT status, gpa
      INTO v_status, v_gpa
      FROM students
     WHERE student_id = :NEW.student_id;

    IF v_status <> 'Active' THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ' || :NEW.student_id || ' has status ' || v_status
        );
    END IF;

    SELECT course_code
      INTO v_course_code
      FROM courses
     WHERE course_id = :NEW.course_id;

    v_num_part := REGEXP_SUBSTR(v_course_code, '[0-9]+');
    IF v_num_part IS NOT NULL AND TO_NUMBER(v_num_part) >= 500 THEN
        IF NVL(v_gpa, 0) < 3.0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_gpa_too_low,
                'Course ' || v_course_code || ' requires GPA >= 3.0 (student GPA: ' ||
                NVL(TO_CHAR(v_gpa, 'FM90.00'), 'NULL') || ')'
            );
        END IF;
    END IF;
END trg_enrollments_before_insert;
/

CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : MUHIRE Daddy | ID: 29637
-- ===========================================
DECLARE
    v_rounded_score enrollments.score%TYPE;
BEGIN
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        IF NVL(:NEW.grade, '#') <> NVL(:OLD.grade, '#') THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_grade_change,
                'Enrollment ' || :NEW.enrollment_id
            );
        END IF;
    END IF;

    IF :NEW.score IS NULL THEN
        :NEW.grade := NULL;
    ELSE
        IF :NEW.score < 0 OR :NEW.score > 100 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'Score ' || :NEW.score || ' out of range [0..100]'
            );
        END IF;

        v_rounded_score := reg_util_pkg.round_score(:NEW.score);
        :NEW.score      := v_rounded_score;
        :NEW.grade      := reg_util_pkg.letter_grade(v_rounded_score);
    END IF;
END trg_enrollments_score;
/

CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_capacity ON courses
FOR EACH ROW
-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_capacity
-- Rules   : R9
-- Author  : MUHIRE Daddy | ID: 29637
-- ===========================================
DECLARE
    v_total_enrollments  NUMBER;
    v_active_enrollments NUMBER;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*)
          INTO v_total_enrollments
          FROM enrollments
         WHERE course_id = :OLD.course_id;

        IF v_total_enrollments > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ' || :OLD.course_code || ' has ' || v_total_enrollments || ' enrollment(s)'
            );
        END IF;
    END IF;

    IF UPDATING('MAX_CAPACITY') THEN
        SELECT COUNT(*)
          INTO v_active_enrollments
          FROM enrollments
         WHERE course_id = :NEW.course_id
           AND status = 'Active';

        IF :NEW.max_capacity < v_active_enrollments THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Course ' || :OLD.course_code || ' has ' || v_active_enrollments ||
                ' Active enrollments; max_capacity cannot be ' || :NEW.max_capacity
            );
        END IF;
    END IF;
END trg_courses_protect;
/