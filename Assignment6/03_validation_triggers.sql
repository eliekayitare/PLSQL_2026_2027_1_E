SET SERVEROUTPUT ON;
SET DEFINE OFF;

-- ============================================================================
-- TRIGGER : trg_students_validate
-- Purpose : Normalizes student names and email, defaults/validates status,
--           and enforces email format (-20101)
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : RWANGABWOBA IGIRANEZA MARIE PAUL | ID: 28210
-- ============================================================================
-- 2.1. trg_students_validate
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
    v_email        VARCHAR2(100);
    v_at_pos       PLS_INTEGER;
    v_dot_after_at PLS_INTEGER;
BEGIN
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));

    IF :NEW.status IS NULL OR TRIM(:NEW.status) IS NULL THEN
        :NEW.status := 'Active';
    ELSE
        :NEW.status := INITCAP(TRIM(:NEW.status));
    END IF;

    IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid status ' || NVL(:NEW.status, 'NULL')
        );
    END IF;

    IF :NEW.email IS NULL OR TRIM(:NEW.email) IS NULL THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Email is required'
        );
    END IF;

    v_email := LOWER(TRIM(:NEW.email));
    :NEW.email := v_email;

    v_at_pos := INSTR(v_email, '@');
    IF v_at_pos <= 1 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Email missing @: ' || v_email
        );
    END IF;

    v_dot_after_at := INSTR(v_email, '.', v_at_pos + 1);
    IF v_dot_after_at = 0 OR v_dot_after_at = LENGTH(v_email) THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Email missing . after @: ' || v_email
        );
    END IF;
END;
/

-- ============================================================================
-- TRIGGER : trg_enrollments_before_insert
-- Purpose : Defaults enrollment_date and status, requires Active student,
--           and enforces GPA >= 3.0 for 500-level courses
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : RWANGABWOBA IGIRANEZA MARIE PAUL | ID: 28210
-- ============================================================================
-- 2.2. trg_enrollments_before_insert
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_stu_status   students.status%TYPE;
    v_stu_gpa      students.gpa%TYPE;
    v_course_code  courses.course_code%TYPE;
    v_digits       VARCHAR2(20);
    v_course_level NUMBER;
BEGIN
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := TRUNC(SYSDATE);
    END IF;

    IF :NEW.status IS NULL OR TRIM(:NEW.status) IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    SELECT status, gpa
    INTO v_stu_status, v_stu_gpa
    FROM students
    WHERE student_id = :NEW.student_id;

    IF NVL(v_stu_status, '') <> 'Active' THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ' || :NEW.student_id || ' is ' || NVL(v_stu_status, 'NULL')
        );
    END IF;

    SELECT course_code
    INTO v_course_code
    FROM courses
    WHERE course_id = :NEW.course_id;

    v_digits := REGEXP_SUBSTR(v_course_code, '[0-9]+');
    IF v_digits IS NOT NULL THEN
        v_course_level := TO_NUMBER(v_digits);
        IF v_course_level >= 500 AND NVL(v_stu_gpa, 0) < 3.0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_gpa_too_low,
                'Student ' || :NEW.student_id || ' GPA ' || NVL(TO_CHAR(v_stu_gpa), 'NULL') ||
                ' < 3.0 for ' || v_course_code
            );
        END IF;
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        NULL;
END;
/

-- ============================================================================
-- TRIGGER : trg_enrollments_score
-- Purpose : Blocks direct grade-only changes, validates score 0..100,
--           rounds score to nearest 0.5, and derives letter grade
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : RWANGABWOBA IGIRANEZA MARIE PAUL | ID: 28210
-- ============================================================================
-- 2.3. trg_enrollments_score
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
DECLARE
    v_rounded_score NUMBER;
BEGIN
    IF UPDATING THEN
        IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
            IF NVL(:NEW.grade, '##') <> NVL(:OLD.grade, '##') THEN
                trg_support_pkg.raise_error(
                    trg_support_pkg.c_err_grade_change,
                    'Direct grade change from ' || NVL(:OLD.grade, 'NULL') || ' to ' || NVL(:NEW.grade, 'NULL')
                );
            END IF;
        END IF;
    END IF;

    IF :NEW.score IS NULL THEN
        :NEW.grade := NULL;
        RETURN;
    END IF;

    IF :NEW.score < 0 OR :NEW.score > 100 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_score,
            'Score ' || :NEW.score || ' out of range 0..100'
        );
    END IF;

    v_rounded_score := reg_util_pkg.round_score(:NEW.score);
    :NEW.score := v_rounded_score;
    :NEW.grade := reg_util_pkg.letter_grade(v_rounded_score);
END;
/

-- ============================================================================
-- TRIGGER : trg_courses_protect
-- Purpose : Prevents deleting courses with enrollments and blocks setting
--           max_students below active enrollment count
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : RWANGABWOBA IGIRANEZA MARIE PAUL | ID: 28210
-- ============================================================================
-- 2.4. trg_courses_protect
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_total_enr  NUMBER;
    v_active_enr NUMBER;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*)
        INTO v_total_enr
        FROM enrollments
        WHERE course_id = :OLD.course_id;

        IF v_total_enr > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ' || :OLD.course_code || ' has ' || v_total_enr || ' enrollment(s)'
            );
        END IF;
    ELSIF UPDATING('MAX_STUDENTS') THEN
        IF :NEW.max_students IS NULL OR :NEW.max_students < 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Invalid max_students ' || NVL(TO_CHAR(:NEW.max_students), 'NULL') ||
                ' for ' || :OLD.course_code
            );
        END IF;

        SELECT COUNT(*)
        INTO v_active_enr
        FROM enrollments
        WHERE course_id = :OLD.course_id
          AND status = 'Active';

        IF :NEW.max_students < v_active_enr THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Course ' || :OLD.course_code || ' has ' || v_active_enr ||
                ' Active enrollments (< ' || :NEW.max_students || ')'
            );
        END IF;
    END IF;
END;
/