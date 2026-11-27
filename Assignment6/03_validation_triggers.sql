
-- ============================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA - TRIGGERS
-- Course: INSY 8311 - Database Development with PL/SQL
-- Phase 2: Row-Level Validation Triggers
-- Author: Kevin Manzi | ID: 28242
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- 2.1 TRIGGER: trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE
-- Level   : ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Purpose : Validate and standardize student names, email
--           addresses and student status.
-- ============================================================

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN

    -- Trim and standardize first name
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));

    -- Trim and standardize last name
    :NEW.last_name := INITCAP(TRIM(:NEW.last_name));


    -- Convert email to lowercase
    IF :NEW.email IS NOT NULL THEN

        :NEW.email := LOWER(TRIM(:NEW.email));

        -- Email must contain @ and a dot after @
        IF INSTR(:NEW.email, '@') = 0
           OR INSTR(:NEW.email, '.', INSTR(:NEW.email, '@') + 1) = 0
        THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_student,
                'Invalid email address'
            );
        END IF;

    END IF;


    -- Default student status to Active
    IF :NEW.status IS NULL THEN

        :NEW.status := 'Active';

    ELSE

        :NEW.status := INITCAP(LOWER(TRIM(:NEW.status)));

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

    END IF;

END;
/

-- ============================================================
-- 2.2 TRIGGER: trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE
-- Level   : ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Purpose : Supply default enrollment values, ensure that
--           only Active students enroll, and enforce the
--           GPA requirement for 500-level courses.
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE

    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
    v_course_level   NUMBER;

BEGIN

    -- R2: Default enrollment date
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;


    -- R2: Default enrollment status
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;


    -- Retrieve student status and GPA
    SELECT status, gpa
    INTO v_student_status, v_student_gpa
    FROM students
    WHERE student_id = :NEW.student_id;


    -- R3: Only Active students may enroll
    IF UPPER(TRIM(v_student_status)) <> 'ACTIVE' THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ID ' || :NEW.student_id ||
            ' is not Active'
        );

    END IF;


    -- Retrieve course code
    SELECT course_code
    INTO v_course_code
    FROM courses
    WHERE course_id = :NEW.course_id;


    -- Extract the numeric course level
    v_course_level :=
        TO_NUMBER(REGEXP_SUBSTR(v_course_code, '[0-9]+'));


    -- R11: 500-level courses require GPA of at least 3.0
    IF v_course_level BETWEEN 500 AND 599
       AND NVL(v_student_gpa, 0) < 3.0
    THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            'Student GPA must be at least 3.0 for course ' ||
            v_course_code
        );

    END IF;

END;
/

-- ============================================================
-- 2.3 TRIGGER: trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE
-- Level   : ROW
-- Events  : INSERT OR UPDATE OF SCORE, GRADE
-- Rules   : R5, R6
-- Purpose : Validate scores, round scores to nearest 0.5,
--           calculate letter grades automatically, and
--           prevent independent grade changes.
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN

    -- R5: A NULL score must have a NULL grade
    IF :NEW.score IS NULL THEN

        IF UPDATING('GRADE')
           AND NVL(:NEW.grade, '#') <> NVL(:OLD.grade, '#')
        THEN

            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_grade_change,
                'Grade cannot be changed independently of score'
            );

        END IF;

        :NEW.grade := NULL;

    ELSE

        -- R5: Score must be between 0 and 100
        IF :NEW.score < 0 OR :NEW.score > 100 THEN

            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'Score must be between 0 and 100'
            );

        END IF;


        -- R6: Prevent changing grade without changing score
        IF UPDATING('GRADE')
           AND NVL(:NEW.score, -1) = NVL(:OLD.score, -1)
           AND NVL(:NEW.grade, '#') <> NVL(:OLD.grade, '#')
        THEN

            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_grade_change,
                'Change the score to change the grade'
            );

        END IF;


        -- R5: Round score to nearest 0.5
        :NEW.score := reg_util_pkg.round_score(:NEW.score);


        -- R5: Calculate grade from rounded score
        :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);

    END IF;

END;
/

-- ============================================================
-- 2.4 TRIGGER: trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE
-- Level   : ROW
-- Events  : DELETE OR UPDATE OF MAX_STUDENTS
-- Rules   : R9
-- Purpose : Prevent deletion of courses that still have
--           enrollments and prevent capacity from being
--           reduced below the current Active enrollments.
-- ============================================================

CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE

    v_enrollment_count NUMBER;
    v_active_count     NUMBER;

BEGIN

    IF DELETING THEN

        -- R9: Check whether the course has any enrollments
        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id;


        IF v_enrollment_count > 0 THEN

            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ' || :OLD.course_code ||
                ' has existing enrollments'
            );

        END IF;

    ELSIF UPDATING('MAX_STUDENTS') THEN

        -- Count current Active enrollments
        SELECT COUNT(*)
        INTO v_active_count
        FROM enrollments
        WHERE course_id = :OLD.course_id
          AND UPPER(TRIM(status)) = 'ACTIVE';


        -- R9: Capacity cannot fall below Active enrollments
        IF :NEW.max_students IS NULL
           OR :NEW.max_students < v_active_count
        THEN

            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Course ' || :OLD.course_code ||
                ' has ' || v_active_count ||
                ' Active enrollments'
            );

        END IF;

    END IF;

END;
/

-- ============================================================
-- END OF PHASE 2
-- ============================================================

-- ============================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA - TRIGGERS
-- Course: INSY 8311 - Database Development with PL/SQL
-- Phase 2: Row-Level Validation Triggers
-- Author: Kevin Manzi | ID: 28242
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- 2.1 TRIGGER: trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE
-- Level   : ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Purpose : Validate and standardize student names, email
--           addresses and student status.
-- ============================================================

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN

    -- Trim and standardize first name
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));

    -- Trim and standardize last name
    :NEW.last_name := INITCAP(TRIM(:NEW.last_name));


    -- Convert email to lowercase
    IF :NEW.email IS NOT NULL THEN

        :NEW.email := LOWER(TRIM(:NEW.email));

        -- Email must contain @ and a dot after @
        IF INSTR(:NEW.email, '@') = 0
           OR INSTR(:NEW.email, '.', INSTR(:NEW.email, '@') + 1) = 0
        THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_student,
                'Invalid email address'
            );
        END IF;

    END IF;


    -- Default student status to Active
    IF :NEW.status IS NULL THEN

        :NEW.status := 'Active';

    ELSE

        :NEW.status := INITCAP(LOWER(TRIM(:NEW.status)));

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

    END IF;

END;
/

-- ============================================================
-- 2.2 TRIGGER: trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE
-- Level   : ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Purpose : Supply default enrollment values, ensure that
--           only Active students enroll, and enforce the
--           GPA requirement for 500-level courses.
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE

    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
    v_course_level   NUMBER;

BEGIN

    -- R2: Default enrollment date
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;


    -- R2: Default enrollment status
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;


    -- Retrieve student status and GPA
    SELECT status, gpa
    INTO v_student_status, v_student_gpa
    FROM students
    WHERE student_id = :NEW.student_id;


    -- R3: Only Active students may enroll
    IF UPPER(TRIM(v_student_status)) <> 'ACTIVE' THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ID ' || :NEW.student_id ||
            ' is not Active'
        );

    END IF;


    -- Retrieve course code
    SELECT course_code
    INTO v_course_code
    FROM courses
    WHERE course_id = :NEW.course_id;


    -- Extract the numeric course level
    v_course_level :=
        TO_NUMBER(REGEXP_SUBSTR(v_course_code, '[0-9]+'));


    -- R11: 500-level courses require GPA of at least 3.0
    IF v_course_level BETWEEN 500 AND 599
       AND NVL(v_student_gpa, 0) < 3.0
    THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            'Student GPA must be at least 3.0 for course ' ||
            v_course_code
        );

    END IF;

END;
/

-- ============================================================
-- 2.3 TRIGGER: trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE
-- Level   : ROW
-- Events  : INSERT OR UPDATE OF SCORE, GRADE
-- Rules   : R5, R6
-- Purpose : Validate scores, round scores to nearest 0.5,
--           calculate letter grades automatically, and
--           prevent independent grade changes.
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN

    -- R5: A NULL score must have a NULL grade
    IF :NEW.score IS NULL THEN

        IF UPDATING('GRADE')
           AND NVL(:NEW.grade, '#') <> NVL(:OLD.grade, '#')
        THEN

            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_grade_change,
                'Grade cannot be changed independently of score'
            );

        END IF;

        :NEW.grade := NULL;

    ELSE

        -- R5: Score must be between 0 and 100
        IF :NEW.score < 0 OR :NEW.score > 100 THEN

            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'Score must be between 0 and 100'
            );

        END IF;


        -- R6: Prevent changing grade without changing score
        IF UPDATING('GRADE')
           AND NVL(:NEW.score, -1) = NVL(:OLD.score, -1)
           AND NVL(:NEW.grade, '#') <> NVL(:OLD.grade, '#')
        THEN

            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_grade_change,
                'Change the score to change the grade'
            );

        END IF;


        -- R5: Round score to nearest 0.5
        :NEW.score := reg_util_pkg.round_score(:NEW.score);


        -- R5: Calculate grade from rounded score
        :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);

    END IF;

END;
/

-- ============================================================
-- 2.4 TRIGGER: trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE
-- Level   : ROW
-- Events  : DELETE OR UPDATE OF MAX_STUDENTS
-- Rules   : R9
-- Purpose : Prevent deletion of courses that still have
--           enrollments and prevent capacity from being
--           reduced below the current Active enrollments.
-- ============================================================

CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE

    v_enrollment_count NUMBER;
    v_active_count     NUMBER;

BEGIN

    IF DELETING THEN

        -- R9: Check whether the course has any enrollments
        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id;


        IF v_enrollment_count > 0 THEN

            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ' || :OLD.course_code ||
                ' has existing enrollments'
            );

        END IF;

    ELSIF UPDATING('MAX_STUDENTS') THEN

        -- Count current Active enrollments
        SELECT COUNT(*)
        INTO v_active_count
        FROM enrollments
        WHERE course_id = :OLD.course_id
          AND UPPER(TRIM(status)) = 'ACTIVE';


        -- R9: Capacity cannot fall below Active enrollments
        IF :NEW.max_students IS NULL
           OR :NEW.max_students < v_active_count
        THEN

            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Course ' || :OLD.course_code ||
                ' has ' || v_active_count ||
                ' Active enrollments'
            );

        END IF;

    END IF;

END;
/

-- ============================================================
-- END OF PHASE 2
-- ============================================================
