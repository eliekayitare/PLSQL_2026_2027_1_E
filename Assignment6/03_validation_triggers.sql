-- ===========================================
-- ASSIGNMENT : 6
-- FILE : 03_validation_triggers.sql
-- PHASE : 2 - ROW-LEVEL VALIDATION TRIGGERS
-- Author : Timee Niwe | ID: 20251SEN047
-- ===========================================


-- ===========================================
-- TRIGGER : trg_students_validate
-- Table : STUDENTS
-- Timing : BEFORE | Level: ROW
-- Events : INSERT OR UPDATE
-- Rules : R1
-- Author : Timee Niwe | ID: 20251SEN047
-- ===========================================

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
    v_at_position NUMBER;
    v_dot_position NUMBER;
BEGIN
    -- Standardize student names.
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));

    -- Standardize and validate email when provided.
    IF :NEW.email IS NOT NULL THEN
        :NEW.email := LOWER(TRIM(:NEW.email));

        v_at_position := INSTR(:NEW.email, '@');

        v_dot_position := INSTR(
            :NEW.email,
            '.',
            v_at_position + 1
        );

        IF v_at_position <= 1
           OR v_dot_position = 0
           OR v_dot_position = LENGTH(:NEW.email) THEN

            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_student,
                'Email must contain @ and a dot after @'
            );
        END IF;
    END IF;

    -- Default student status.
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    ELSE
        :NEW.status := INITCAP(TRIM(:NEW.status));
    END IF;

    -- Validate student status.
    IF :NEW.status NOT IN (
        'Active',
        'Inactive',
        'Suspended',
        'Graduated'
    ) THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student status: ' || :NEW.status
        );
    END IF;
END;
/
SHOW ERRORS TRIGGER trg_students_validate;


-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Table : ENROLLMENTS
-- Timing : BEFORE | Level: ROW
-- Events : INSERT
-- Rules : R2, R3, R11
-- Author : Timee Niwe | ID: 20251SEN047
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
BEGIN
    -- Set default enrollment date.
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    -- Set default enrollment status.
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- Retrieve student status and GPA.
    SELECT status, gpa
    INTO v_student_status, v_student_gpa
    FROM students
    WHERE student_id = :NEW.student_id;

    -- Only active students may enroll.
    IF v_student_status <> 'Active' THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ID ' || :NEW.student_id ||
            ' is not Active'
        );
    END IF;

    -- Retrieve course code.
    SELECT course_code
    INTO v_course_code
    FROM courses
    WHERE course_id = :NEW.course_id;

    -- 500-level courses require GPA of at least 3.0.
    IF REGEXP_LIKE(
        UPPER(TRIM(v_course_code)),
        '^[A-Z]+5[0-9]{2}$'
    ) THEN

        IF NVL(v_student_gpa, 0) < 3.0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_gpa_too_low,
                'Student GPA must be at least 3.0 for course ' ||
                v_course_code
            );
        END IF;
    END IF;
END;
/
SHOW ERRORS TRIGGER trg_enrollments_before_insert;


-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table : ENROLLMENTS
-- Timing : BEFORE | Level: ROW
-- Events : INSERT OR UPDATE OF score, grade
-- Rules : R5, R6
-- Author : Timee Niwe | ID: 20251SEN047
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    -- A grade cannot be changed without changing the score.
    IF UPDATING THEN
        IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_grade_change,
                'Update the score instead of changing the grade directly'
            );
        END IF;
    END IF;

    -- Validate and standardize score.
    IF :NEW.score IS NOT NULL THEN

        IF :NEW.score < 0 OR :NEW.score > 100 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'Score must be between 0 and 100'
            );
        END IF;

        -- Round score to the nearest 0.5.
        :NEW.score := reg_util_pkg.round_score(:NEW.score);

        -- Derive grade from the final score.
        :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);

    ELSE
        -- A NULL score must have a NULL grade.
        :NEW.grade := NULL;
    END IF;
END;
/
SHOW ERRORS TRIGGER trg_enrollments_score;


-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table : COURSES
-- Timing : BEFORE | Level: ROW
-- Events : DELETE OR UPDATE OF max_students
-- Rules : R9
-- Author : Timee Niwe | ID: 20251SEN047
-- ===========================================

CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_enrollment_count NUMBER;
    v_active_count     NUMBER;
BEGIN
    -- Prevent deletion of a course with enrollments.
    IF DELETING THEN

        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id;

        IF v_enrollment_count > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ID ' || :OLD.course_id ||
                ' has existing enrollments'
            );
        END IF;

    -- Prevent capacity from becoming lower than
    -- the current number of active enrollments.
    ELSIF UPDATING('MAX_STUDENTS') THEN

        SELECT COUNT(*)
        INTO v_active_count
        FROM enrollments
        WHERE course_id = :OLD.course_id
          AND status = 'Active';

        IF :NEW.max_students IS NOT NULL
           AND v_active_count > :NEW.max_students THEN

            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Course ID ' || :OLD.course_id ||
                ' currently has ' || v_active_count ||
                ' active enrollments'
            );
        END IF;
    END IF;
END;
/
SHOW ERRORS TRIGGER trg_courses_protect;


-- ===========================================
-- END OF PHASE 2
-- ===========================================
SELECT
    TRIGGER_NAME,
    STATUS
FROM USER_TRIGGERS
WHERE TRIGGER_NAME IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT'
)
ORDER BY TRIGGER_NAME;