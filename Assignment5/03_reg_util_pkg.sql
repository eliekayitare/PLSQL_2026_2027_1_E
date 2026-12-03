-- ============================================================================
-- SCRIPT  : 03_reg_util_pkg.sql
-- PURPOSE : Shared utility functions and overloaded helpers for Registrar Module 2.0
-- AUTHOR  : Senga Samuel Beni | ID: 24002
-- RULES   : R3, R5, R6, R9, R10
-- ============================================================================

-- ============================================================================
-- PACKAGE : reg_util_pkg (Specification)
-- Purpose : Pure SQL-callable utility functions and overloaded lookups (R3, R5, R6, R10)
-- Public  : letter_grade, round_score, student_name (2 versions),
--           seats_left (2 versions), format_rwf
-- Author  : Senga Samuel Beni | ID: 24002
-- ============================================================================
CREATE OR REPLACE PACKAGE reg_util_pkg IS

    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2;

    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER;

    -- Overloaded student_name (Version 1: by ID, Version 2: by first & last name)
    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2;
    FUNCTION student_name(p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) RETURN VARCHAR2;

    -- Overloaded seats_left (Version 1: by course ID, Version 2: by course code)
    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER;
    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER;

    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2;

END reg_util_pkg;
/

/*
OVERLOADING EXPLANATION:
Oracle resolves overloaded subprograms at compile time by inspecting the subprogram's
signature—specifically the number of formal parameters, their order, and their data type
families (e.g., NUMBER vs. VARCHAR2). For student_name, Version 1 takes 1 parameter
(NUMBER) while Version 2 takes 2 parameters (VARCHAR2, VARCHAR2). For seats_left,
Version 1 takes a NUMBER (p_course_id) whereas Version 2 takes a VARCHAR2 (p_course_code).
Two overloaded versions that both take a single NUMBER parameter (such as seats_left by
course_id vs. seats_left by department_id) would fail to compile or raise PLS-00307
("too many declarations of '...' match this call") because NUMBER shares the same data
type family and Oracle cannot distinguish them by parameter name alone in positional calls.
*/

-- ============================================================================
-- PACKAGE : reg_util_pkg (Body)
-- Purpose : Implementation of shared pure functions without DML (Rule R9)
-- Author  : Senga Samuel Beni | ID: 24002
-- ============================================================================
CREATE OR REPLACE PACKAGE BODY reg_util_pkg IS

    -- ------------------------------------------------------------------------
    -- FUNCTION: letter_grade
    -- Purpose : Converts numeric score to letter grade A-F; NULL if score is NULL
    -- Params  : p_score IN NUMBER
    -- Rules   : R6
    -- ------------------------------------------------------------------------
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN CASE
            WHEN p_score >= reg_constants_pkg.c_grade_a THEN 'A'
            WHEN p_score >= reg_constants_pkg.c_grade_b THEN 'B'
            WHEN p_score >= reg_constants_pkg.c_grade_c THEN 'C'
            WHEN p_score >= reg_constants_pkg.c_grade_d THEN 'D'
            ELSE 'F'
        END;
    END letter_grade;

    -- ------------------------------------------------------------------------
    -- FUNCTION: round_score
    -- Purpose : Rounds a score to the nearest 0.5 step defined in reg_constants_pkg
    -- Params  : p_score IN NUMBER
    -- Rules   : R5
    -- ------------------------------------------------------------------------
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN ROUND(p_score / reg_constants_pkg.c_score_step) * reg_constants_pkg.c_score_step;
    END round_score;

    -- ------------------------------------------------------------------------
    -- FUNCTION: student_name (Version 1 - by student_id)
    -- Purpose : Looks up student's formatted full name; returns 'Unknown student' if missing
    -- Params  : p_student_id IN NUMBER
    -- Rules   : N/A
    -- ------------------------------------------------------------------------
    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS
        v_first students.first_name%TYPE;
        v_last  students.last_name%TYPE;
    BEGIN
        SELECT first_name, last_name
          INTO v_first, v_last
          FROM students
         WHERE student_id = p_student_id;

        RETURN student_name(v_first, v_last);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;

    -- ------------------------------------------------------------------------
    -- FUNCTION: student_name (Version 2 - by first_name and last_name)
    -- Purpose : Trims and formats first and last name in proper case
    -- Params  : p_first_name IN VARCHAR2, p_last_name IN VARCHAR2
    -- Rules   : N/A
    -- ------------------------------------------------------------------------
    FUNCTION student_name(p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name));
    END student_name;

    -- ------------------------------------------------------------------------
    -- FUNCTION: seats_left (Version 1 - by course_id)
    -- Purpose : Calculates max_students minus Active enrollments; NULL if course missing
    -- Params  : p_course_id IN NUMBER
    -- Rules   : R3
    -- ------------------------------------------------------------------------
    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS
        v_max    courses.max_students%TYPE;
        v_active NUMBER;
    BEGIN
        SELECT max_students
          INTO v_max
          FROM courses
         WHERE course_id = p_course_id;

        SELECT COUNT(*)
          INTO v_active
          FROM enrollments
         WHERE course_id = p_course_id
           AND status = reg_constants_pkg.c_status_active;

        RETURN (v_max - v_active);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- ------------------------------------------------------------------------
    -- FUNCTION: seats_left (Version 2 - by course_code)
    -- Purpose : Resolves course_id from course_code and delegates to seats_left(p_course_id)
    -- Params  : p_course_code IN VARCHAR2
    -- Rules   : R3
    -- ------------------------------------------------------------------------
    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id
          INTO v_course_id
          FROM courses
         WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));

        RETURN seats_left(v_course_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- ------------------------------------------------------------------------
    -- FUNCTION: format_rwf
    -- Purpose : Formats a numeric amount as 'RWF 1,500,000'
    -- Params  : p_amount IN NUMBER
    -- Rules   : R10
    -- ------------------------------------------------------------------------
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN 'RWF ' || TRIM(TO_CHAR(p_amount, '999,999,999,990'));
    END format_rwf;

END reg_util_pkg;
/

-- ----------------------------------------------------------------------------
-- Verification SELECT Query (Calls all 7 public functions on real rows)
-- ----------------------------------------------------------------------------
SELECT
    e.enrollment_id,
    reg_util_pkg.student_name(s.student_id) AS name_by_id,
    reg_util_pkg.student_name(s.first_name, s.last_name) AS name_by_parts,
    c.course_code,
    reg_util_pkg.seats_left(c.course_id) AS seats_by_id,
    reg_util_pkg.seats_left(c.course_code) AS seats_by_code,
    e.score AS raw_score,
    reg_util_pkg.round_score(e.score) AS rounded_score,
    reg_util_pkg.letter_grade(reg_util_pkg.round_score(e.score)) AS grade,
    reg_util_pkg.format_rwf(c.credits * reg_constants_pkg.c_tuition_per_credit) AS course_tuition
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id
WHERE ROWNUM <= 5;