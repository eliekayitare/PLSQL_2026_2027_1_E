
-- =========================================================
-- AUCA - Database Development with PL/SQL
-- Assignment 5: Registrar Module 2.0
-- Phase 2: Utility Package
-- Student ID: 26233
-- =========================================================

-- ---------------------------------------------------------
-- PACKAGE SPECIFICATION
-- ---------------------------------------------------------

CREATE OR REPLACE PACKAGE reg_util_pkg AS

-- Author: Jarwin Worquie Monboe
-- Student ID: 26233
-- Assignment 5: Registrar Module 2.0

-- Convert score to letter grade
FUNCTION letter_grade(
    p_score NUMBER
) RETURN VARCHAR2;

-- Round score to nearest 0.5
FUNCTION round_score(
    p_score NUMBER
) RETURN NUMBER;

-- Return student name using student ID
FUNCTION student_name(
    p_student_id NUMBER
) RETURN VARCHAR2;

-- Overloaded function: return student name using names
FUNCTION student_name(
    p_first_name VARCHAR2,
    p_last_name VARCHAR2
) RETURN VARCHAR2;

-- Return available seats using course ID
FUNCTION seats_left(
    p_course_id NUMBER
) RETURN NUMBER;

-- Overloaded function: return available seats using course code
FUNCTION seats_left(
    p_course_code VARCHAR2
) RETURN NUMBER;

-- Format an amount in Rwandan Francs
FUNCTION format_rwf(
    p_amount NUMBER
) RETURN VARCHAR2;

END reg_util_pkg;
/

-- ---------------------------------------------------------
-- PACKAGE BODY
-- ---------------------------------------------------------

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    -- Author: Jarwin Worquie Monboe
    -- Student ID: 26233
    -- Assignment 5: Registrar Module 2.0

    -- 1. Convert score to letter grade
    FUNCTION letter_grade(p_score NUMBER) RETURN VARCHAR2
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

    -- 2. Round score to nearest 0.5
    FUNCTION round_score(p_score NUMBER) RETURN NUMBER
    IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN ROUND(
            p_score / reg_constants_pkg.c_rounding_step
        ) * reg_constants_pkg.c_rounding_step;
    END round_score;

    -- 3. Student name using student ID
    FUNCTION student_name(p_student_id NUMBER) RETURN VARCHAR2
    IS
        v_name VARCHAR2(200);
    BEGIN
        SELECT first_name || ' ' || last_name
        INTO v_name
        FROM students
        WHERE student_id = p_student_id;

        RETURN v_name;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;

    -- 4. Student name using first and last name
    FUNCTION student_name(
        p_first_name VARCHAR2,
        p_last_name VARCHAR2
    ) RETURN VARCHAR2
    IS
    BEGIN
        RETURN TRIM(p_first_name || ' ' || p_last_name);
    END student_name;

    -- 5. Available seats using course ID
    FUNCTION seats_left(p_course_id NUMBER) RETURN NUMBER
    IS
        v_seats NUMBER;
    BEGIN
        SELECT c.max_students -
               (SELECT COUNT(*)
                FROM enrollments e
                WHERE e.course_id = c.course_id
                AND e.status = reg_constants_pkg.c_status_active)
        INTO v_seats
        FROM courses c
        WHERE c.course_id = p_course_id;

        RETURN GREATEST(v_seats, 0);

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- 6. Available seats using course code
    -- This version calls the course ID version.
    FUNCTION seats_left(p_course_code VARCHAR2) RETURN NUMBER
    IS
        v_course_id NUMBER;
    BEGIN
        SELECT course_id
        INTO v_course_id
        FROM courses
        WHERE UPPER(course_code) = UPPER(p_course_code);

        RETURN seats_left(v_course_id);

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- 7. Format amount in RWF
    FUNCTION format_rwf(p_amount NUMBER) RETURN VARCHAR2
    IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN 'RWF ' ||
               TO_CHAR(
                   p_amount,
                   'FM999G999G999G990',
                   'NLS_NUMERIC_CHARACTERS=''.,'''
               );
    END format_rwf;

    /*
      OVERLOADING EXPLANATION:

      Oracle identifies the correct overloaded function using
      the number, order and data types of its parameters.

      student_name(1001) calls the NUMBER version.
      student_name('Alice','Johnson') calls the two VARCHAR2 version.

      Two functions with the same number and data types of
      parameters cannot be distinguished through overloading.
    */

END reg_util_pkg;
/

-- =========================================================
-- END OF 03_reg_util_pkg.sql
-- =========================================================
