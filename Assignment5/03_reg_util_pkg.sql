
-- ============================================================
-- AUCA - INSY 8311
-- ASSIGNMENT 5: REGISTRAR MODULE 2.0
-- PHASE 2: REG_UTIL_PKG
--
-- PACKAGE: REG_UTIL_PKG
-- PURPOSE:
-- Provides reusable utility functions for the Registrar Module.
--
-- PUBLIC ELEMENTS:
-- 1. letter_grade(p_score) - Returns a letter grade.
-- 2. round_score(p_score) - Rounds a score to the nearest 0.5.
-- 3. student_name(p_student_id) - Returns a student's full name.
-- 4. student_name(p_first_name, p_last_name) - Builds a full name.
-- 5. seats_left(p_course_id) - Returns available course seats.
-- 6. seats_left(p_course_code) - Returns available seats by code.
-- 7. format_rwf(p_amount) - Formats an amount in Rwandan francs.
--
-- AUTHOR: Emerance Himbazwe
-- STUDENT ID: 28769
-- ============================================================


-- ============================================================
-- PACKAGE SPECIFICATION
-- ============================================================

CREATE OR REPLACE PACKAGE reg_util_pkg AS

    -- Returns the letter grade for a score.
    FUNCTION letter_grade(
        p_score NUMBER
    ) RETURN VARCHAR2;

    -- Rounds a score to the nearest 0.5.
    FUNCTION round_score(
        p_score NUMBER
    ) RETURN NUMBER;

    -- Returns a student's full name using the student ID.
    FUNCTION student_name(
        p_student_id NUMBER
    ) RETURN VARCHAR2;

    -- Builds a student's full name from first and last names.
    FUNCTION student_name(
        p_first_name VARCHAR2,
        p_last_name VARCHAR2
    ) RETURN VARCHAR2;

    -- Returns available seats using the course ID.
    FUNCTION seats_left(
        p_course_id NUMBER
    ) RETURN NUMBER;

    -- Returns available seats using the course code.
    FUNCTION seats_left(
        p_course_code VARCHAR2
    ) RETURN NUMBER;

    -- Formats an amount in Rwandan francs.
    FUNCTION format_rwf(
        p_amount NUMBER
    ) RETURN VARCHAR2;

END reg_util_pkg;
/

-- ============================================================
-- PACKAGE BODY
-- ============================================================

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    -- --------------------------------------------------------
    -- FUNCTION: letter_grade
    -- PURPOSE: Returns the letter grade for a score.
    -- PARAMETER: p_score - The student's score.
    -- RULE: R6 - Applies the required grading boundaries.
    -- --------------------------------------------------------

    FUNCTION letter_grade(
        p_score NUMBER
    ) RETURN VARCHAR2
    IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;

        ELSIF p_score >= reg_constants_pkg.c_grade_a_min THEN
            RETURN 'A';

        ELSIF p_score >= reg_constants_pkg.c_grade_b_min THEN
            RETURN 'B';

        ELSIF p_score >= reg_constants_pkg.c_grade_c_min THEN
            RETURN 'C';

        ELSIF p_score >= reg_constants_pkg.c_grade_d_min THEN
            RETURN 'D';

        ELSE
            RETURN 'F';
        END IF;
    END letter_grade;


    -- --------------------------------------------------------
    -- FUNCTION: round_score
    -- PURPOSE: Rounds a score to the nearest 0.5.
    -- PARAMETER: p_score - The score to round.
    -- RULE: R5 - Uses the required rounding interval.
    -- --------------------------------------------------------

    FUNCTION round_score(
        p_score NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN ROUND(
            p_score / reg_constants_pkg.c_score_rounding
        ) * reg_constants_pkg.c_score_rounding;
    END round_score;


    -- --------------------------------------------------------
    -- FUNCTION: student_name
    -- PURPOSE: Retrieves a student's full name using student ID.
    -- PARAMETER: p_student_id - The student's ID.
    -- RETURNS: 'Unknown student' when no matching student exists.
    -- --------------------------------------------------------

    FUNCTION student_name(
        p_student_id NUMBER
    ) RETURN VARCHAR2
    IS
        v_full_name VARCHAR2(200);
    BEGIN
        SELECT INITCAP(TRIM(first_name || ' ' || last_name))
        INTO v_full_name
        FROM students
        WHERE student_id = p_student_id;

        RETURN v_full_name;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;


    -- --------------------------------------------------------
    -- FUNCTION: student_name
    -- PURPOSE: Builds a full name from first and last names.
    -- PARAMETERS:
    --   p_first_name - Student's first name.
    --   p_last_name  - Student's last name.
    -- RETURNS: A trimmed name in proper case.
    -- --------------------------------------------------------

    FUNCTION student_name(
        p_first_name VARCHAR2,
        p_last_name VARCHAR2
    ) RETURN VARCHAR2
    IS
    BEGIN
        RETURN INITCAP(
            TRIM(p_first_name || ' ' || p_last_name)
        );
    END student_name;


    -- --------------------------------------------------------
    -- FUNCTION: seats_left
    -- PURPOSE: Calculates available seats using course ID.
    -- PARAMETER: p_course_id - The course ID.
    -- RETURNS: NULL when the course does not exist.
    -- --------------------------------------------------------

    FUNCTION seats_left(
        p_course_id NUMBER
    ) RETURN NUMBER
    IS
        v_max_students NUMBER;
        v_active_count NUMBER;
    BEGIN
        SELECT max_students
        INTO v_max_students
        FROM courses
        WHERE course_id = p_course_id;

        SELECT COUNT(*)
        INTO v_active_count
        FROM enrollments
        WHERE course_id = p_course_id
          AND status = reg_constants_pkg.c_enrollment_status_active;

        RETURN v_max_students - v_active_count;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;


    -- --------------------------------------------------------
    -- FUNCTION: seats_left
    -- PURPOSE: Calculates available seats using course code.
    -- PARAMETER: p_course_code - The course code.
    -- NOTE: Calls the course ID version to avoid repeating
    --       the seat calculation.
    -- --------------------------------------------------------

    FUNCTION seats_left(
        p_course_code VARCHAR2
    ) RETURN NUMBER
    IS
        v_course_id NUMBER;
    BEGIN
        SELECT course_id
        INTO v_course_id
        FROM courses
        WHERE course_code = p_course_code;

        RETURN seats_left(v_course_id);

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;


    -- --------------------------------------------------------
    -- FUNCTION: format_rwf
    -- PURPOSE: Formats an amount using RWF currency notation.
    -- PARAMETER: p_amount - The amount to format.
    -- EXAMPLE: RWF 1,500,000
    -- --------------------------------------------------------

    FUNCTION format_rwf(
        p_amount NUMBER
    ) RETURN VARCHAR2
    IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN 'RWF ' ||
               TO_CHAR(
                   p_amount,
                   'FM999G999G999G999G990',
                   'NLS_NUMERIC_CHARACTERS=''.,'''
               );
    END format_rwf;

END reg_util_pkg;
/

-- ============================================================
-- AUCA - INSY 8311
-- ASSIGNMENT 5: REGISTRAR MODULE 2.0
-- PHASE 2: REG_UTIL_PKG TESTING
--
-- PURPOSE:
-- Tests every public function in REG_UTIL_PKG using real
-- records from the STUDENTS, ENROLLMENTS and COURSES tables.
--
-- TESTS:
-- 1. letter_grade(p_score)
-- 2. round_score(p_score)
-- 3. student_name(p_student_id)
-- 4. student_name(p_first_name, p_last_name)
-- 5. seats_left(p_course_id)
-- 6. seats_left(p_course_code)
-- 7. format_rwf(p_amount)
--
-- The query does not modify database records.
-- ============================================================

SELECT
    e.score AS original_score,

    reg_util_pkg.letter_grade(e.score)
        AS letter_grade,

    reg_util_pkg.round_score(e.score)
        AS rounded_score,

    reg_util_pkg.student_name(s.student_id)
        AS name_by_student_id,

    reg_util_pkg.student_name(
        s.first_name,
        s.last_name
    ) AS name_by_first_and_last_name,

    reg_util_pkg.seats_left(c.course_id)
        AS seats_by_course_id,

    reg_util_pkg.seats_left(c.course_code)
        AS seats_by_course_code,

    reg_util_pkg.format_rwf(c.credits * 150000)
        AS formatted_tuition

FROM students s

JOIN enrollments e
    ON s.student_id = e.student_id

JOIN courses c
    ON e.course_id = c.course_id

WHERE e.score IS NOT NULL
  AND ROWNUM = 1;
