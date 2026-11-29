-- ============================================================================
-- File: 03_validation_triggers.sql
-- Phase 2: BEFORE Row-Level Validation Triggers (INSY 8311 - Assignment 6)
-- Author: ONDO ABESSOLO Diamant Anthony | ID: 26237
-- ============================================================================

-- ============================================================================
-- TRIGGER: trg_students_validate
-- Table  : STUDENTS
-- Timing : BEFORE   Level: ROW
-- Events : INSERT OR UPDATE
-- Rules  : R1
-- Author : ONDO ABESSOLO Diamant Anthony   ID: 26237
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_students_validate
    BEFORE INSERT OR UPDATE ON students
    FOR EACH ROW
DECLARE
    v_at_pos  PLS_INTEGER;
    v_dot_pos PLS_INTEGER;
BEGIN
    IF :NEW.first_name IS NOT NULL THEN
        :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    END IF;

    IF :NEW.last_name IS NOT NULL THEN
        :NEW.last_name := INITCAP(TRIM(:NEW.last_name));
    END IF;

    IF :NEW.email IS NOT NULL THEN
        :NEW.email := LOWER(TRIM(:NEW.email));
    END IF;

    IF :NEW.status IS NULL OR TRIM(:NEW.status) IS NULL THEN
        :NEW.status := 'Active';
    ELSE
        :NEW.status := TRIM(:NEW.status);
    END IF;

    IF :NEW.email IS NULL
       OR INSTR(:NEW.email, ' ') > 0 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student email: ' || NVL(:NEW.email, 'NULL')
        );
    END IF;

    v_at_pos  := INSTR(:NEW.email, '@');
    v_dot_pos := INSTR(:NEW.email, '.', v_at_pos + 1);

    IF v_at_pos = 0 OR v_dot_pos = 0 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Email must contain @ and a dot after @: ' || :NEW.email
        );
    END IF;

    IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student status: ' || :NEW.status
        );
    END IF;
END trg_students_validate;
/

-- ============================================================================
-- TRIGGER: trg_enrollments_before_insert
-- Table  : ENROLLMENTS
-- Timing : BEFORE   Level: ROW
-- Events : INSERT
-- Rules  : R2, R3, R11
-- Author : ONDO ABESSOLO Diamant Anthony   ID: 26237
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
    BEFORE INSERT ON enrollments
    FOR EACH ROW
DECLARE
    v_stu_status  students.status%TYPE;
    v_stu_gpa     students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_digits      VARCHAR2(30);
    v_course_num  NUMBER;
BEGIN
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    IF :NEW.status IS NULL OR TRIM(:NEW.status) IS NULL THEN
        :NEW.status := 'Active';
    ELSE
        :NEW.status := TRIM(:NEW.status);
    END IF;

    BEGIN
        SELECT status, NVL(gpa, 0)
          INTO v_stu_status, v_stu_gpa
          FROM students
         WHERE student_id = :NEW.student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN;
    END;

    IF v_stu_status <> 'Active' THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ' || :NEW.student_id || ' status is ' || v_stu_status
        );
    END IF;

    BEGIN
        SELECT course_code
          INTO v_course_code
          FROM courses
         WHERE course_id = :NEW.course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN;
    END;

    v_digits := REGEXP_SUBSTR(v_course_code, '[0-9]+');
    IF v_digits IS NOT NULL THEN
        v_course_num := TO_NUMBER(v_digits);
        IF v_course_num >= 500 AND v_course_num < 600
           AND v_stu_gpa < 3.0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_gpa_too_low,
                'Student ' || :NEW.student_id || ' GPA ' ||
                TO_CHAR(v_stu_gpa, 'FM990.00') ||
                ' is below 3.0 for 500-level course ' || v_course_code
            );
        END IF;
    END IF;
END trg_enrollments_before_insert;
/

-- ============================================================================
-- TRIGGER: trg_enrollments_score
-- Table  : ENROLLMENTS
-- Timing : BEFORE   Level: ROW
-- Events : INSERT OR UPDATE OF score, grade
-- Rules  : R5, R6
-- Author : ONDO ABESSOLO Diamant Anthony   ID: 26237
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
    BEFORE INSERT OR UPDATE OF score, grade ON enrollments
    FOR EACH ROW
BEGIN
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        IF NVL(:NEW.grade, '~') <> NVL(:OLD.grade, '~') THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_grade_change,
                'Enrollment ' || :NEW.enrollment_id || ' grade cannot be modified directly'
            );
        END IF;
    END IF;

    IF INSERTING OR UPDATING('SCORE') THEN
        IF :NEW.score IS NULL THEN
            :NEW.grade := NULL;
        ELSE
            IF :NEW.score < 0 OR :NEW.score > 100 THEN
                trg_support_pkg.raise_error(
                    trg_support_pkg.c_err_invalid_score,
                    'Invalid score ' || :NEW.score || ' for enrollment ' || :NEW.enrollment_id
                );
            END IF;

            :NEW.score := reg_util_pkg.round_score(:NEW.score);
            :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
        END IF;
    END IF;
END trg_enrollments_score;
/

-- ============================================================================
-- TRIGGER: trg_courses_protect
-- Table  : COURSES
-- Timing : BEFORE   Level: ROW
-- Events : DELETE OR UPDATE OF max_students
-- Rules  : R9
-- Author : ONDO ABESSOLO Diamant Anthony   ID: 26237
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_courses_protect
    BEFORE DELETE OR UPDATE OF max_students ON courses
    FOR EACH ROW
DECLARE
    v_any_enr_cnt    NUMBER := 0;
    v_active_enr_cnt NUMBER := 0;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*)
          INTO v_any_enr_cnt
          FROM enrollments
         WHERE course_id = :OLD.course_id;

        IF v_any_enr_cnt > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ' || :OLD.course_code || ' has ' || v_any_enr_cnt || ' enrollment(s)'
            );
        END IF;
    END IF;

    IF UPDATING('MAX_STUDENTS') THEN
        SELECT COUNT(*)
          INTO v_active_enr_cnt
          FROM enrollments
         WHERE course_id = :OLD.course_id
           AND status = 'Active';

        IF NVL(:NEW.max_students, 0) < v_active_enr_cnt THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Course ' || :OLD.course_code || ' has ' || v_active_enr_cnt ||
                ' active enrollment(s); cannot set max_students to ' || NVL(TO_CHAR(:NEW.max_students), 'NULL')
            );
        END IF;
    END IF;
END trg_courses_protect;
/