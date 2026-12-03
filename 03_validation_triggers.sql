
-- =====================================================
-- AUCA REGISTRAR MODULE - ASSIGNMENT 6
-- PHASE 2: ROW-LEVEL VALIDATION TRIGGERS
-- Student: Ishimwe Vanessa
-- Student ID: 27968
-- =====================================================

SET SERVEROUTPUT ON;

-- =====================================================
-- TRIGGER 1: TRG_STUDENTS_VALIDATE
-- Table   : STUDENTS
-- Timing  : BEFORE
-- Level   : ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Purpose : Validate and format student information
-- =====================================================

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
    -- Format student names
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));

    -- Convert email to lowercase
    :NEW.email := LOWER(TRIM(:NEW.email));

    -- Set default status
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    ELSE
        :NEW.status := INITCAP(TRIM(:NEW.status));
    END IF;

    -- Validate student information
    IF :NEW.first_name IS NULL
       OR :NEW.last_name IS NULL
       OR :NEW.email IS NULL
       OR NOT REGEXP_LIKE(
           :NEW.email,
           '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$'
       )
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student name or email'
        );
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

-- =====================================================
-- TRIGGER 2: TRG_ENROLLMENTS_BEFORE_INSERT
-- Table   : ENROLLMENTS
-- Timing  : BEFORE
-- Level   : ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Purpose : Set defaults and validate enrollment
-- =====================================================

CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
BEGIN
    -- Set default enrollment date
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    -- Set default enrollment status
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- Read student and course information
    SELECT s.status,
           s.gpa,
           c.course_code
    INTO v_student_status,
         v_student_gpa,
         v_course_code
    FROM students s
    CROSS JOIN courses c
    WHERE s.student_id = :NEW.student_id
      AND c.course_id = :NEW.course_id;

    -- R3: Student must be Active
    IF v_student_status <> 'Active' THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student is not Active'
        );
    END IF;

    -- R11: 500-level courses require GPA >= 3.0
    IF REGEXP_LIKE(v_course_code, '5[0-9]{2}$')
       AND NVL(v_student_gpa, 0) < 3.0
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            'GPA below 3.0 for 500-level course'
        );
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Student or course does not exist'
        );
END;
/

-- =====================================================
-- TRIGGER 3: TRG_ENROLLMENTS_SCORE
-- Table   : ENROLLMENTS
-- Timing  : BEFORE
-- Level   : ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R5, R6
-- Purpose : Validate scores and derive letter grades
-- =====================================================

CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE ON enrollments
FOR EACH ROW
BEGIN
    -- R6: Prevent direct grade changes
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Change the score instead of changing the grade'
        );
    END IF;

    -- R5: Validate and process score
    IF INSERTING OR UPDATING('SCORE') THEN

        IF :NEW.score IS NOT NULL THEN

            IF :NEW.score < 0 OR :NEW.score > 100 THEN
                trg_support_pkg.raise_error(
                    trg_support_pkg.c_err_invalid_score,
                    'Score must be between 0 and 100'
                );
            END IF;

            -- Round score and calculate grade
            :NEW.score := reg_util_pkg.round_score(:NEW.score);

            :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);

        ELSE
            :NEW.grade := NULL;
        END IF;

    END IF;

END;
/

-- =====================================================
-- TRIGGER 4: TRG_COURSES_PROTECT
-- Table   : COURSES
-- Timing  : BEFORE
-- Level   : ROW
-- Events  : DELETE OR UPDATE
-- Rules   : R9
-- Purpose : Protect courses with existing enrollments
-- =====================================================

CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE ON courses
FOR EACH ROW
DECLARE
    v_enrollment_count NUMBER;
BEGIN

    -- R9: Prevent deleting courses with enrollments
    IF DELETING THEN

        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id;

        IF v_enrollment_count > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course has existing enrollments'
            );
        END IF;

    END IF;

    -- R9: Protect minimum course capacity
    IF UPDATING('MAX_STUDENTS') THEN

        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id
          AND status = 'Active';

        IF :NEW.max_students < v_enrollment_count THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Capacity cannot be below active enrollments'
            );
        END IF;

    END IF;

END;
/

-- =====================================================
-- PHASE 2: VERIFY TRIGGER STATUS
-- =====================================================

PROMPT =========================================
PROMPT PHASE 2 - TRIGGER STATUS
PROMPT =========================================

SELECT trigger_name,
       table_name,
       status,
       trigger_type,
       triggering_event
FROM user_triggers
WHERE trigger_name IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT'
)
ORDER BY trigger_name;

-- =====================================================
-- CHECK COMPILATION ERRORS
-- =====================================================

PROMPT =========================================
PROMPT PHASE 2 - COMPILATION ERRORS
PROMPT =========================================

SELECT name,
       type,
       line,
       position,
       text
FROM user_errors
WHERE name IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT'
)
ORDER BY name, sequence;

-- =====================================================
-- END OF PHASE 2
-- =====================================================

PROMPT PHASE 2 COMPLETED
