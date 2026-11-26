
-- ============================================================
-- ASSIGNMENT 6: GUARDING REGISTRAR DATA - TRIGGERS
-- FILE: 03_validation_triggers.sql
-- AUTHOR: ISARO ROXANE
-- STUDENT ID: 28762
-- SCHEMA: LECTURER
--
-- PURPOSE:
-- Implement validation triggers for STUDENTS, ENROLLMENTS,
-- and COURSES using TRG_SUPPORT_PKG and REG_UTIL_PKG.
--
-- RULES IMPLEMENTED:
-- R1  - Validate and normalize student information.
-- R2  - Apply enrollment date and status defaults.
-- R3  - Reject enrollment by non-active students.
-- R5  - Validate, round, and calculate enrollment scores.
-- R6  - Prevent independent grade changes.
-- R9  - Protect courses from deletion and unsafe capacity changes.
-- R11 - Enforce GPA requirements for 500-level courses.
-- ============================================================


-- ============================================================
-- TRIGGER 1: TRG_STUDENTS_VALIDATE
-- RULE: R1
--
-- PURPOSE:
-- Normalize student names and email addresses, apply the
-- default student status, and validate student information.
--
-- TABLE: STUDENTS
-- TIMING: BEFORE
-- LEVEL: ROW
-- EVENTS: INSERT OR UPDATE
-- AUTHOR: ISARO ROXANE
-- STUDENT ID: 28762
-- ============================================================

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
    -- Normalize student names
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));

    -- Normalize email
    IF :NEW.email IS NOT NULL THEN
        :NEW.email := LOWER(TRIM(:NEW.email));
    END IF;

    -- Default student status
    :NEW.status := NVL(TRIM(:NEW.status), 'Active');

    -- Validate first name
    IF :NEW.first_name IS NULL THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'First name is required'
        );
    END IF;

    -- Validate last name
    IF :NEW.last_name IS NULL THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Last name is required'
        );
    END IF;

    -- Validate email format when provided
    IF :NEW.email IS NOT NULL THEN
        IF INSTR(:NEW.email, '@') = 0
           OR INSTR(:NEW.email, '.', INSTR(:NEW.email, '@') + 1) = 0
        THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_student,
                'Email must contain @ and a dot after @'
            );
        END IF;
    END IF;

    -- Validate student status
    IF :NEW.status NOT IN (
        'Active',
        'Inactive',
        'Suspended',
        'Graduated'
    ) THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student status'
        );
    END IF;
END;
/


-- ============================================================
-- TRIGGER 2: TRG_ENROLLMENTS_BEFORE_INSERT
-- RULES: R2, R3, R11
--
-- PURPOSE:
-- Apply enrollment defaults, reject enrollment by students
-- who are not active, and enforce the GPA requirement for
-- 500-level courses.
--
-- TABLE: ENROLLMENTS
-- TIMING: BEFORE
-- LEVEL: ROW
-- EVENTS: INSERT
-- AUTHOR: ISARO ROXANE
-- STUDENT ID: 28762
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
BEGIN
    -- Apply enrollment defaults
    :NEW.enrollment_date := NVL(
        :NEW.enrollment_date,
        SYSDATE
    );

    :NEW.status := NVL(
        TRIM(:NEW.status),
        'Active'
    );

    -- Retrieve student information
    SELECT status, gpa
    INTO v_student_status, v_student_gpa
    FROM students
    WHERE student_id = :NEW.student_id;

    -- Retrieve course information
    SELECT course_code
    INTO v_course_code
    FROM courses
    WHERE course_id = :NEW.course_id;

    -- R3: Only active students may enroll
    IF v_student_status <> 'Active'
       OR v_student_status IS NULL
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ID ' || :NEW.student_id
        );
    END IF;

    -- R11: GPA requirement for 500-level courses
    IF REGEXP_LIKE(v_course_code, '5[0-9][0-9]') THEN
        IF v_student_gpa IS NULL OR v_student_gpa < 3.0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_gpa_too_low,
                'Student GPA must be at least 3.0 for '
                || v_course_code
            );
        END IF;
    END IF;
END;
/


-- ============================================================
-- TRIGGER 3: TRG_ENROLLMENTS_SCORE
-- RULES: R5, R6
--
-- PURPOSE:
-- Validate enrollment scores, round scores using REG_UTIL_PKG,
-- automatically calculate letter grades, and prevent direct
-- grade changes without updating the score.
--
-- TABLE: ENROLLMENTS
-- TIMING: BEFORE
-- LEVEL: ROW
-- EVENTS: INSERT OR UPDATE OF SCORE, GRADE
-- AUTHOR: ISARO ROXANE
-- STUDENT ID: 28762
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    -- R6: Prevent changing the grade independently
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Update SCORE instead of GRADE'
        );
    END IF;

    -- R5: Validate and process score
    IF :NEW.score IS NOT NULL THEN

        -- Validate score range
        IF :NEW.score < 0 OR :NEW.score > 100 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'Score must be between 0 and 100'
            );
        END IF;

        -- Round score using shared utility package
        :NEW.score := reg_util_pkg.round_score(
            :NEW.score
        );

        -- Automatically calculate letter grade
        :NEW.grade := reg_util_pkg.letter_grade(
            :NEW.score
        );

    ELSE
        -- NULL score must produce NULL grade
        :NEW.grade := NULL;
    END IF;
END;
/


-- ============================================================
-- TRIGGER 4: TRG_COURSES_PROTECT
-- RULE: R9
--
-- PURPOSE:
-- Prevent deletion of courses that have enrollments and
-- prevent reducing course capacity below active enrollment.
--
-- TABLE: COURSES
-- TIMING: BEFORE
-- LEVEL: ROW
-- EVENTS: DELETE OR UPDATE OF MAX_STUDENTS
-- AUTHOR: ISARO ROXANE
-- STUDENT ID: 28762
-- ============================================================

CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_enrollment_count NUMBER;
    v_active_count     NUMBER;
BEGIN
    -- R9: Prevent deletion of courses with enrollments
    IF DELETING THEN
        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id;

        IF v_enrollment_count > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ID ' || :OLD.course_id
            );
        END IF;
    END IF;

    -- R9: Prevent unsafe capacity reduction
    IF UPDATING('MAX_STUDENTS') THEN
        SELECT COUNT(*)
        INTO v_active_count
        FROM enrollments
        WHERE course_id = :OLD.course_id
          AND status = 'Active';

        IF :NEW.max_students < v_active_count THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Active enrollments: ' || v_active_count
            );
        END IF;
    END IF;
END;
/


-- ============================================================
-- END OF FILE: 03_validation_triggers.sql
-- ============================================================
