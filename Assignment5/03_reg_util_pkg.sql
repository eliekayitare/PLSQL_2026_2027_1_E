-- ============================================================
-- ASSIGNMENT 5: REGISTRAR MODULE 2.0
-- FILE: 03_reg_util_pkg.sql
-- PURPOSE: Provide reusable utility functions for registration,
-- student information, course capacity, grading and currency.
-- ============================================================

-- ============================================================
-- PACKAGE SPECIFICATION
-- PUBLIC FUNCTIONS
-- ============================================================

CREATE OR REPLACE PACKAGE reg_util_pkg AS

    -- Return the letter grade corresponding to a score.
    FUNCTION letter_grade(
        p_score IN NUMBER
    ) RETURN VARCHAR2;

    -- Round a score to the nearest 0.5.
    FUNCTION round_score(
        p_score IN NUMBER
    ) RETURN NUMBER;

    -- Return a student's full name using their student ID.
    FUNCTION student_name(
        p_student_id IN NUMBER
    ) RETURN VARCHAR2;

    -- Return a properly formatted full name using first and last name.
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name IN VARCHAR2
    ) RETURN VARCHAR2;

    -- Return the number of available seats using a course ID.
    FUNCTION seats_left(
        p_course_id IN NUMBER
    ) RETURN NUMBER;

    -- Return available seats using a course code.
    FUNCTION seats_left(
        p_course_code IN VARCHAR2
    ) RETURN NUMBER;

    -- Format a monetary amount in Rwandan francs.
    FUNCTION format_rwf(
        p_amount IN NUMBER
    ) RETURN VARCHAR2;

END reg_util_pkg;
/

-- ============================================================
-- PACKAGE BODY
-- IMPLEMENTATION OF PUBLIC FUNCTIONS
-- ============================================================

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    -- --------------------------------------------------------
    -- FUNCTION: LETTER_GRADE
    -- PURPOSE: Convert a numerical score into a letter grade.
    -- PARAMETER: p_score - numerical score.
    -- RULES: Uses grade boundaries from REG_CONSTANTS_PKG.
    -- --------------------------------------------------------

    FUNCTION letter_grade(
        p_score IN NUMBER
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
    -- FUNCTION: ROUND_SCORE
    -- PURPOSE: Round a score to the nearest 0.5.
    -- PARAMETER: p_score - score to be rounded.
    -- RULES: Uses the rounding step from REG_CONSTANTS_PKG.
    -- --------------------------------------------------------

    FUNCTION round_score(
        p_score IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN ROUND(
            p_score / reg_constants_pkg.c_rounding_step
        ) * reg_constants_pkg.c_rounding_step;

    END round_score;


    -- --------------------------------------------------------
    -- FUNCTION: STUDENT_NAME (NUMBER)
    -- PURPOSE: Retrieve a student's full name using student ID.
    -- PARAMETER: p_student_id - student's unique ID.
    -- --------------------------------------------------------

    FUNCTION student_name(
        p_student_id IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_full_name VARCHAR2(101);
    BEGIN
        SELECT INITCAP(TRIM(first_name) || ' ' || TRIM(last_name))
        INTO v_full_name
        FROM students
        WHERE student_id = p_student_id;

        RETURN v_full_name;
    END student_name;


    -- --------------------------------------------------------
    -- FUNCTION: STUDENT_NAME (VARCHAR2, VARCHAR2)
    -- PURPOSE: Format a full name from first and last names.
    -- PARAMETERS: p_first_name and p_last_name.
    -- --------------------------------------------------------

    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name IN VARCHAR2
    ) RETURN VARCHAR2
    IS
    BEGIN
        RETURN INITCAP(
            TRIM(p_first_name) || ' ' || TRIM(p_last_name)
        );
    END student_name;


    -- --------------------------------------------------------
    -- FUNCTION: SEATS_LEFT (NUMBER)
    -- PURPOSE: Calculate available seats using course ID.
    -- PARAMETER: p_course_id - unique course ID.
    -- RULES: Counts only active enrollments.
    -- --------------------------------------------------------

    FUNCTION seats_left(
        p_course_id IN NUMBER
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
          AND status = reg_constants_pkg.c_enrollment_active;

        RETURN GREATEST(v_max_students - v_active_count, 0);
    END seats_left;


    -- --------------------------------------------------------
    -- FUNCTION: SEATS_LEFT (VARCHAR2)
    -- PURPOSE: Calculate available seats using course code.
    -- PARAMETER: p_course_code - unique course code.
    -- RULES: Calls the course ID version of SEATS_LEFT.
    -- --------------------------------------------------------

    FUNCTION seats_left(
        p_course_code IN VARCHAR2
    ) RETURN NUMBER
    IS
        v_course_id NUMBER;
    BEGIN
        SELECT course_id
        INTO v_course_id
        FROM courses
        WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));

        RETURN seats_left(v_course_id);
    END seats_left;


    -- --------------------------------------------------------
    -- FUNCTION: FORMAT_RWF
    -- PURPOSE: Format an amount as Rwandan francs.
    -- PARAMETER: p_amount - monetary amount.
    -- --------------------------------------------------------

    FUNCTION format_rwf(
        p_amount IN NUMBER
    ) RETURN VARCHAR2
    IS
    BEGIN
        RETURN TO_CHAR(
            p_amount,
            'FM999G999G999G999G990',
            'NLS_NUMERIC_CHARACTERS = ''.,'''
        ) || ' RWF';
    END format_rwf;

END reg_util_pkg;
/

-- ============================================================
-- END OF REG_UTIL_PKG
-- ============================================================