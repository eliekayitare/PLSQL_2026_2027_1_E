-- =====================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA
-- Trigger: TRG_STUDENTS_VALIDATE
-- Purpose: Validates and formats student information.
-- Table: STUDENTS
-- Timing: BEFORE
-- Level: ROW
-- Events: INSERT OR UPDATE
-- Rules Enforced: R1
-- Author: Mugisha Francois
-- Student ID: 20251SEN149
-- =====================================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
    -- Format student names
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));

    -- Format email when provided
    IF :NEW.email IS NOT NULL THEN
        :NEW.email := LOWER(TRIM(:NEW.email));

        -- Validate email format
        IF INSTR(:NEW.email, '@') = 0
           OR INSTR(:NEW.email, '.', INSTR(:NEW.email, '@')) = 0
        THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_student,
                'Invalid email format'
            );
        END IF;
    END IF;

    -- Set default student status
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    ELSE
        :NEW.status := INITCAP(TRIM(:NEW.status));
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

**Trigger 2  TRG_ENROLLMENTS_BEFORE_INSERT **
-- =====================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA
-- Trigger: TRG_ENROLLMENTS_BEFORE_INSERT
-- Purpose: Sets enrollment defaults and validates
--          student eligibility for course enrollment.
-- Table: ENROLLMENTS
-- Timing: BEFORE
-- Level: ROW
-- Events: INSERT
-- Rules Enforced: R2, R3, R11
-- Author: Mugisha Francois
-- Student ID: 20251SEN149
-- =====================================================


CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
BEGIN
    -- R2: Set default enrollment date and status
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- Get the student's status and GPA
    SELECT status, gpa
    INTO v_student_status, v_student_gpa
    FROM students
    WHERE student_id = :NEW.student_id;

    -- R3: Only active students can enroll
    IF v_student_status <> 'Active' THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ID: ' || :NEW.student_id
        );
    END IF;

    -- Get the course code
    SELECT course_code
    INTO v_course_code
    FROM courses
    WHERE course_id = :NEW.course_id;

    -- R11: 500-level courses require GPA >= 3.0
    IF REGEXP_LIKE(v_course_code, '^[A-Z]+5[0-9]{2}$') THEN
        IF v_student_gpa IS NULL OR v_student_gpa < 3.0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_gpa_too_low,
                'Student GPA must be at least 3.0 for 500-level courses'
            );
        END IF;
    END IF;
END;
/


** Trigger 3 TRG_ENROLLMENTS_SCORE**

-- =====================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA
-- Trigger: TRG_ENROLLMENTS_SCORE
-- Purpose: Validates scores and automatically derives
--          grades while preventing independent grade changes.
-- Table: ENROLLMENTS
-- Timing: BEFORE
-- Level: ROW
-- Events: INSERT OR UPDATE OF SCORE, GRADE
-- Rules Enforced: R5, R6
-- Author: Mugisha Francois
-- Student ID: 20251SEN149
-- =====================================================

CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    -- R5: Validate and process the score
    IF INSERTING OR UPDATING('SCORE') THEN

        IF :NEW.score IS NOT NULL THEN

            IF :NEW.score < 0 OR :NEW.score > 100 THEN
                trg_support_pkg.raise_error(
                    trg_support_pkg.c_err_invalid_score,
                    'Score must be between 0 and 100'
                );
            END IF;

            -- Round score to nearest 0.5
            :NEW.score := reg_util_pkg.round_score(:NEW.score);

        END IF;

        -- Automatically derive the grade
        :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);

    -- R6: Prevent independent grade changes
    ELSIF UPDATING('GRADE') THEN

        IF NVL(:NEW.grade, '~') <> NVL(:OLD.grade, '~') THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_grade_change,
                'Update the score instead of changing the grade'
            );
        END IF;

    END IF;
END;
/

Trigger 4 TRG_COURSES_PROJECT
-- =====================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA
-- Trigger: TRG_COURSES_PROTECT
-- Purpose: Prevents deletion of courses with enrollments
--          and capacity reductions below active enrollment.
-- Table: COURSES
-- Timing: BEFORE
-- Level: ROW
-- Events: DELETE OR UPDATE OF MAX_STUDENTS
-- Rules Enforced: R9
-- Author: Mugisha Francois
-- Student ID: 20251SEN149
-- =====================================================

CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_enrollment_count NUMBER;
    v_active_count     NUMBER;
BEGIN
    -- R9: Prevent deleting a course with enrollments
    IF DELETING THEN
        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id;

        IF v_enrollment_count > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ID: ' || :OLD.course_id
            );
        END IF;
    END IF;

    -- R9: Protect course capacity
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

**Tests**
--Testing1 whether all are enabled
SELECT
    trigger_name,
    status
FROM user_triggers
WHERE trigger_name IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT'
)
ORDER BY trigger_name;


--Testing if there is any compilation error
 SELECT name, type, line, position, text
FROM user_errors
WHERE name IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT'
)
ORDER BY name, sequence;