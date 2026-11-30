
-- ============================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA - TRIGGERS
-- PHASE 2: ROW-LEVEL VALIDATION TRIGGERS
-- Course: INSY 8311 - Database Development with PL/SQL
-- Author: Umwali Keza Kenia
-- Student ID: 29079
-- ============================================================


-- ============================================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Umwali Keza Kenia | ID: 29079
-- Purpose : Standardize student names and email addresses,
--           apply the default status and validate student data.
-- ============================================================

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
    -- Standardize student names.
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));

    -- Standardize and validate email.
    :NEW.email := LOWER(TRIM(:NEW.email));

    IF :NEW.email IS NULL
       OR INSTR(:NEW.email, '@') <= 1
       OR INSTR(:NEW.email, '.', INSTR(:NEW.email, '@') + 1) = 0
       OR INSTR(:NEW.email, '.', INSTR(:NEW.email, '@') + 1)
          = LENGTH(:NEW.email)
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Email must contain @ and a period after @'
        );
    END IF;

    -- Apply the default student status.
    IF :NEW.status IS NULL OR TRIM(:NEW.status) IS NULL THEN
        :NEW.status := 'Active';
    ELSE
        :NEW.status := INITCAP(TRIM(:NEW.status));
    END IF;

    -- Validate permitted student statuses.
    IF :NEW.status NOT IN
       ('Active', 'Inactive', 'Suspended', 'Graduated')
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student status: ' || :NEW.status
        );
    END IF;
END;
/


-- ============================================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Umwali Keza Kenia | ID: 29079
-- Purpose : Apply enrollment defaults, allow only Active
--           students and enforce the 500-level GPA requirement.
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
BEGIN
    -- R2: Apply enrollment date and status defaults.
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- Retrieve student and course information.
    -- Foreign key constraints handle missing parent records.
    BEGIN
        SELECT s.status, s.gpa, c.course_code
        INTO v_student_status, v_student_gpa, v_course_code
        FROM students s
        CROSS JOIN courses c
        WHERE s.student_id = :NEW.student_id
          AND c.course_id = :NEW.course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            NULL;
    END;

    -- R3: Only Active students may be enrolled.
    IF v_student_status IS NOT NULL
       AND UPPER(TRIM(v_student_status)) <> 'ACTIVE'
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ID ' || :NEW.student_id ||
            ' is not Active'
        );
    END IF;

    -- R11: 500-level courses require a GPA of at least 3.0.
    IF v_course_code IS NOT NULL
       AND REGEXP_LIKE(v_course_code, '^[A-Z]+5[0-9]{2}$')
       AND NVL(v_student_gpa, 0) < 3.0
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            'Student GPA must be at least 3.0 for course '
            || v_course_code
        );
    END IF;
END;
/


-- ============================================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Umwali Keza Kenia | ID: 29079
-- Purpose : Validate and round scores, automatically derive
--           grades and prevent independent grade changes.
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    -- R6: Prevent changing a grade without changing its score.
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Update the score instead of changing the grade directly'
        );
    END IF;

    -- R5: Process scores during INSERT or score UPDATE.
    IF INSERTING OR UPDATING('SCORE') THEN

        -- A NULL score must produce a NULL grade.
        IF :NEW.score IS NULL THEN
            :NEW.grade := NULL;
        ELSE
            -- Validate the permitted score range.
            IF :NEW.score < 0 OR :NEW.score > 100 THEN
                trg_support_pkg.raise_error(
                    trg_support_pkg.c_err_invalid_score,
                    'Score must be between 0 and 100'
                );
            END IF;

            -- Round the score to the nearest 0.5.
            :NEW.score := reg_util_pkg.round_score(:NEW.score);

            -- Automatically calculate the letter grade.
            :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
        END IF;
    END IF;
END;
/


-- ============================================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Umwali Keza Kenia | ID: 29079
-- Purpose : Prevent deletion of courses with enrollments and
--           prevent capacity from falling below active
--           enrollment numbers.
-- ============================================================

CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_enrollment_count NUMBER;
BEGIN
    -- R9: A course with enrollments cannot be deleted.
    IF DELETING THEN
        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id;

        IF v_enrollment_count > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ' || :OLD.course_code ||
                ' cannot be deleted because it has enrollments'
            );
        END IF;
    END IF;

    -- R9: Capacity cannot be lower than active enrollments.
    IF UPDATING('MAX_STUDENTS') THEN
        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id
          AND status = 'Active';

        IF :NEW.max_students IS NOT NULL
           AND :NEW.max_students < v_enrollment_count
        THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Capacity cannot be lower than ' ||
                v_enrollment_count || ' active enrollments'
            );
        END IF;
    END IF;
END;
/


-- ============================================================
-- PHASE 2: TRIGGER COMPILATION VERIFICATION
-- ============================================================

PROMPT ==========================================
PROMPT PHASE 2 - TRIGGER COMPILATION STATUS
PROMPT ==========================================

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type = 'TRIGGER'
AND object_name IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT'
)
ORDER BY object_name;


-- ============================================================
-- PHASE 2: TRIGGER ENABLEMENT VERIFICATION
-- ============================================================

PROMPT ==========================================
PROMPT PHASE 2 - TRIGGER ENABLEMENT
PROMPT ==========================================

SELECT trigger_name,
       status
FROM user_triggers
WHERE trigger_name IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT'
)
ORDER BY trigger_name;


-- ============================================================
-- PHASE 2: COMPILATION ERROR CHECK
-- ============================================================

PROMPT ==========================================
PROMPT PHASE 2 - COMPILATION ERRORS
PROMPT ==========================================

SELECT name,
       type,
       line,
       position,
       text
FROM user_errors
WHERE type = 'TRIGGER'
AND name IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT'
)
ORDER BY name, sequence;
