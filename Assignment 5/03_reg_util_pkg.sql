-- =====================================================
-- ASSIGNMENT 5 - PHASE 2
-- REG_UTIL_PKG: SHARED FUNCTIONS AND OVERLOADING
-- =====================================================

SET SERVEROUTPUT ON;

PROMPT =====================================================
PROMPT ASSIGNMENT 5 - PHASE 2
PROMPT REG_UTIL_PKG
PROMPT =====================================================


-- =====================================================
-- 1. PACKAGE SPECIFICATION
-- =====================================================

CREATE OR REPLACE PACKAGE reg_util_pkg AS

    FUNCTION letter_grade(
        p_score IN NUMBER
    ) RETURN VARCHAR2;

    FUNCTION round_score(
        p_score IN NUMBER
    ) RETURN NUMBER;

    FUNCTION student_name(
        p_student_id IN NUMBER
    ) RETURN VARCHAR2;

    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2;

    FUNCTION seats_left(
        p_course_id IN NUMBER
    ) RETURN NUMBER;

    FUNCTION seats_left(
        p_course_code IN VARCHAR2
    ) RETURN NUMBER;

    FUNCTION format_rwf(
        p_amount IN NUMBER
    ) RETURN VARCHAR2;

END reg_util_pkg;
/

SHOW ERRORS PACKAGE reg_util_pkg;


-- =====================================================
-- 2. PACKAGE BODY
-- =====================================================

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS


    -- -------------------------------------------------
    -- FUNCTION: LETTER_GRADE
    -- Returns the letter grade for a score.
    -- Returns NULL when the score is NULL.
    -- -------------------------------------------------

    FUNCTION letter_grade(
        p_score IN NUMBER
    ) RETURN VARCHAR2
    IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;

        ELSIF p_score >= reg_constants_pkg.c_grade_a THEN
            RETURN 'A';

        ELSIF p_score >= reg_constants_pkg.c_grade_b THEN
            RETURN 'B';

        ELSIF p_score >= reg_constants_pkg.c_grade_c THEN
            RETURN 'C';

        ELSIF p_score >= reg_constants_pkg.c_grade_d THEN
            RETURN 'D';

        ELSE
            RETURN 'F';
        END IF;
    END letter_grade;


    -- -------------------------------------------------
    -- FUNCTION: ROUND_SCORE
    -- Rounds a score to the nearest 0.5.
    -- -------------------------------------------------

    FUNCTION round_score(
        p_score IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN ROUND(
            p_score / reg_constants_pkg.c_round_step
        ) * reg_constants_pkg.c_round_step;

    END round_score;


    -- -------------------------------------------------
    -- FUNCTION: STUDENT_NAME (VERSION 1)
    -- Returns the full name using the student ID.
    -- Returns 'Unknown student' if the student is absent.
    -- -------------------------------------------------

    FUNCTION student_name(
        p_student_id IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_first_name students.first_name%TYPE;
        v_last_name  students.last_name%TYPE;

    BEGIN
        SELECT first_name, last_name
        INTO v_first_name, v_last_name
        FROM students
        WHERE student_id = p_student_id;

        RETURN student_name(v_first_name, v_last_name);

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';

    END student_name;


    -- -------------------------------------------------
    -- FUNCTION: STUDENT_NAME (VERSION 2)
    -- Builds a name using first name and last name.
    -- Trims spaces and returns the name in proper case.
    -- -------------------------------------------------

    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2
    IS
    BEGIN
        RETURN INITCAP(
            TRIM(p_first_name) || ' ' || TRIM(p_last_name)
        );
    END student_name;


    -- -------------------------------------------------
    -- FUNCTION: SEATS_LEFT (VERSION 1)
    -- Calculates remaining seats using course ID.
    -- Returns NULL if the course does not exist.
    -- -------------------------------------------------

    FUNCTION seats_left(
        p_course_id IN NUMBER
    ) RETURN NUMBER
    IS
        v_max_students NUMBER;
        v_enrolled    NUMBER;

    BEGIN
        SELECT max_students
        INTO v_max_students
        FROM courses
        WHERE course_id = p_course_id;

        SELECT COUNT(*)
        INTO v_enrolled
        FROM enrollments
        WHERE course_id = p_course_id
          AND status = reg_constants_pkg.c_enrollment_active;

        RETURN v_max_students - v_enrolled;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;

    END seats_left;


    -- -------------------------------------------------
    -- FUNCTION: SEATS_LEFT (VERSION 2)
    -- Finds course by code.
    -- Calls version 1 using the course ID instead of
    -- repeating the seats calculation.
    -- -------------------------------------------------

    FUNCTION seats_left(
        p_course_code IN VARCHAR2
    ) RETURN NUMBER
    IS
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


    -- -------------------------------------------------
    -- FUNCTION: FORMAT_RWF
    -- Formats a numeric amount as RWF currency text.
    -- Example: RWF 1,500,000
    -- -------------------------------------------------

    FUNCTION format_rwf(
        p_amount IN NUMBER
    ) RETURN VARCHAR2
    IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN 'RWF ' ||
               TO_CHAR(
                   p_amount,
                   'FM999,999,999,999,990'
               );

    END format_rwf;


END reg_util_pkg;
/

SHOW ERRORS PACKAGE BODY reg_util_pkg;


-- =====================================================
-- 3. REQUIRED OVERLOADING EXPLANATION
-- =====================================================

/*
Oracle determines which overloaded function to execute by
looking at the number, order, and data types of the
arguments supplied in the function call.

For student_name:
    student_name(student_id)
    calls the version that accepts NUMBER.

    student_name(first_name, last_name)
    calls the version that accepts two VARCHAR2 values.

For seats_left:
    seats_left(course_id)
    calls the version that accepts NUMBER.

    seats_left(course_code)
    calls the version that accepts VARCHAR2.

Two functions with the same name and the same parameter
count and data types cannot be overloaded just by changing
their parameter names. Oracle would not be able to
distinguish which function to execute.

All functions in this package only retrieve or calculate
values. They do not insert, update, or delete data.
*/


-- =====================================================
-- 4. REAL ROW FUNCTION TESTS
-- Calls all seven public functions in one SELECT.
-- =====================================================

PROMPT
PROMPT --- REG_UTIL_PKG FUNCTION TESTS ---

SELECT
    s.student_id,

    reg_util_pkg.student_name(s.student_id)
        AS name_by_id,

    reg_util_pkg.student_name(
        s.first_name,
        s.last_name
    ) AS name_by_parts,

    e.score,

    reg_util_pkg.letter_grade(e.score)
        AS calculated_grade,

    reg_util_pkg.round_score(e.score)
        AS rounded_score,

    c.course_id,

    c.course_code,

    reg_util_pkg.seats_left(c.course_id)
        AS seats_by_id,

    reg_util_pkg.seats_left(c.course_code)
        AS seats_by_code,

    reg_util_pkg.format_rwf(c.credits * 150000)
        AS course_tuition

FROM students s

JOIN enrollments e
    ON e.student_id = s.student_id

JOIN courses c
    ON c.course_id = e.course_id

WHERE ROWNUM <= 10

ORDER BY s.student_id, c.course_code;


-- =====================================================
-- 5. ROUNDING TEST
-- =====================================================

PROMPT
PROMPT --- ROUNDING CHECK ---

SELECT
    87.3 AS original_score,

    reg_util_pkg.round_score(87.3)
        AS rounded_score,

    reg_util_pkg.letter_grade(
        reg_util_pkg.round_score(87.3)
    ) AS grade

FROM dual;


-- =====================================================
-- 6. NULL SCORE TEST
-- =====================================================

PROMPT
PROMPT --- NULL SCORE CHECK ---

SELECT
    reg_util_pkg.round_score(NULL)
        AS null_rounded_score,

    reg_util_pkg.letter_grade(NULL)
        AS null_grade

FROM dual;


-- =====================================================
-- 7. UNKNOWN STUDENT TEST
-- =====================================================

PROMPT
PROMPT --- UNKNOWN STUDENT CHECK ---

SELECT
    reg_util_pkg.student_name(999999)
        AS unknown_student

FROM dual;


-- =====================================================
-- 8. UNKNOWN COURSE TEST
-- =====================================================

PROMPT
PROMPT --- UNKNOWN COURSE CHECK ---

SELECT
    reg_util_pkg.seats_left(999999)
        AS unknown_course_id,

    reg_util_pkg.seats_left('UNKNOWN')
        AS unknown_course_code

FROM dual;


-- =====================================================
-- 9. PACKAGE STATUS VERIFICATION
-- =====================================================

PROMPT
PROMPT --- PACKAGE STATUS ---

SELECT
    object_name,
    object_type,
    status

FROM user_objects

WHERE object_name = 'REG_UTIL_PKG'

ORDER BY object_type;


-- =====================================================
-- 10. PACKAGE COMPILATION ERRORS
-- =====================================================

PROMPT
PROMPT --- PACKAGE ERRORS ---

SELECT
    name,
    type,
    line,
    position,
    text

FROM user_errors

WHERE name = 'REG_UTIL_PKG'

ORDER BY sequence;


-- =====================================================
-- 11. PACKAGE SOURCE VERIFICATION
-- =====================================================

PROMPT
PROMPT --- PACKAGE SOURCE ---

SELECT
    line,
    text

FROM user_source

WHERE name = 'REG_UTIL_PKG'

ORDER BY line;


-- =====================================================
-- PHASE 2 COMPLETE
-- =====================================================

PROMPT
PROMPT =====================================================
PROMPT PHASE 2 SCRIPT FINISHED
PROMPT =====================================================