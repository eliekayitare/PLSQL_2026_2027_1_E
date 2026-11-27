
-- =====================================================
-- ASSIGNMENT 5: REGISTRAR MODULE 2.0
-- PHASE 2: UTILITY PACKAGE
-- Package: REG_UTIL_PKG
-- Purpose: Provide reusable functions for registrar operations
-- Public: letter_grade, round_score, student_name,
--         seats_left and format_rwf
-- Author: [UMUTONIWASE Sonia]
-- Student ID: [20251IMA013]
-- =====================================================
PHASE 2: UTILITY PACKAGE
CODE:

CREATE OR REPLACE PACKAGE reg_util_pkg AS

    FUNCTION letter_grade (
        p_score IN NUMBER
    ) RETURN VARCHAR2;

    FUNCTION round_score (
        p_score IN NUMBER
    ) RETURN NUMBER;

    FUNCTION student_name (
        p_student_id IN NUMBER
    ) RETURN VARCHAR2;

    FUNCTION student_name (
        p_first_name IN VARCHAR2,
        p_last_name IN VARCHAR2
    ) RETURN VARCHAR2;

    FUNCTION seats_left (
        p_course_id IN NUMBER
    ) RETURN NUMBER;

    FUNCTION seats_left (
        p_course_code IN VARCHAR2
    ) RETURN NUMBER;

    FUNCTION format_rwf (
        p_amount IN NUMBER
    ) RETURN VARCHAR2;

END reg_util_pkg;
/
-- This package specification declares seven public functions.
-- They handle grades, score rounding, student names,
-- available course seats and currency formatting.
-- Student_name and seats_left each have two versions.
-- These functions can be reused by other packages and SQL queries. 

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    -- =========================================
    -- FUNCTION: letter_grade
    -- Purpose: Convert a score into a letter grade.
    -- Parameter: p_score - student's score.
    -- Rule: R6
    -- =========================================

    FUNCTION letter_grade (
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


    -- =========================================
    -- FUNCTION: round_score
    -- Purpose: Round a score to the nearest 0.5.
    -- Parameter: p_score - student's score.
    -- Rule: R5
    -- =========================================

    FUNCTION round_score (
        p_score IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN ROUND(
            p_score / reg_constants_pkg.c_round_step
        ) * reg_constants_pkg.c_round_step;
    END round_score;


    -- =========================================
    -- FUNCTION: student_name (Version 1)
    -- Purpose: Find a student's full name.
    -- Parameter: p_student_id - student ID.
    -- =========================================

    FUNCTION student_name (
        p_student_id IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_first_name STUDENTS.FIRST_NAME%TYPE;
        v_last_name  STUDENTS.LAST_NAME%TYPE;
    BEGIN
        SELECT FIRST_NAME, LAST_NAME
        INTO v_first_name, v_last_name
        FROM STUDENTS
        WHERE STUDENT_ID = p_student_id;

        RETURN student_name(v_first_name, v_last_name);

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;


    -- =========================================
    -- FUNCTION: student_name (Version 2)
    -- Purpose: Build a full name from two names.
    -- Parameters: p_first_name, p_last_name.
    -- =========================================

    FUNCTION student_name (
        p_first_name IN VARCHAR2,
        p_last_name IN VARCHAR2
    ) RETURN VARCHAR2
    IS
    BEGIN
        RETURN INITCAP(
            TRIM(p_first_name) || ' ' || TRIM(p_last_name)
        );
    END student_name;


    -- =========================================
    -- FUNCTION: seats_left (Version 1)
    -- Purpose: Calculate available seats using course ID.
    -- Parameter: p_course_id - course ID.
    -- =========================================

    FUNCTION seats_left (
        p_course_id IN NUMBER
    ) RETURN NUMBER
    IS
        v_max_students NUMBER;
        v_active_count NUMBER;
    BEGIN
        SELECT MAX_STUDENTS
        INTO v_max_students
        FROM COURSES
        WHERE COURSE_ID = p_course_id;

        SELECT COUNT(*)
        INTO v_active_count
        FROM ENROLLMENTS
        WHERE COURSE_ID = p_course_id
          AND STATUS = reg_constants_pkg.c_enrollment_active;

        RETURN v_max_students - v_active_count;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;


    -- =========================================
    -- FUNCTION: seats_left (Version 2)
    -- Purpose: Calculate available seats using course code.
    -- Parameter: p_course_code - course code.
    -- =========================================

    FUNCTION seats_left (
        p_course_code IN VARCHAR2
    ) RETURN NUMBER
    IS
        v_course_id COURSES.COURSE_ID%TYPE;
    BEGIN
        SELECT COURSE_ID
        INTO v_course_id
        FROM COURSES
        WHERE COURSE_CODE = p_course_code;

        RETURN seats_left(v_course_id);

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;


    -- =========================================
    -- FUNCTION: format_rwf
    -- Purpose: Format an amount as RWF currency.
    -- Parameter: p_amount - amount to format.
    -- =========================================

    FUNCTION format_rwf (
        p_amount IN NUMBER
    ) RETURN VARCHAR2
    IS
    BEGIN
        RETURN 'RWF ' || TO_CHAR(
            p_amount,
            'FM999G999G999G990',
            'NLS_NUMERIC_CHARACTERS=''.,'''
        );
    END format_rwf;

END reg_util_pkg;
/ 

-- This package body implements the seven utility functions.
-- It converts scores into grades and rounds scores.
-- It finds student names and calculates available seats.
-- It also formats amounts using RWF currency.
-- The overloaded functions have different parameter types
-- or numbers of parameters. 
SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'REG_UTIL_PKG'
ORDER BY OBJECT_TYPE;


-- =========================================
-- PHASE 2.3: TEST UTILITY FUNCTIONS
-- =========================================

SELECT
    reg_util_pkg.letter_grade(95) AS GRADE,
    reg_util_pkg.round_score(78.3) AS ROUNDED_SCORE,
    reg_util_pkg.student_name(1001) AS STUDENT_NAME,
    reg_util_pkg.student_name('alice', 'johnson') AS BUILT_NAME,
    reg_util_pkg.seats_left(1) AS SEATS_BY_ID,
    reg_util_pkg.seats_left('CS101') AS SEATS_BY_CODE,
    reg_util_pkg.format_rwf(150000) AS FORMATTED_AMOUNT
FROM DUAL;
-- This query tests all seven utility functions.
-- It checks grade conversion and score rounding.
-- It tests both versions of student_name and seats_left.
-- It also checks currency formatting. 


SELECT 'By Course ID' AS TEST,
       reg_util_pkg.seats_left(1) AS RESULT
FROM DUAL
UNION ALL
SELECT 'By Course Code',
       reg_util_pkg.seats_left('CS101')
FROM DUAL;
