-- ============================================
-- Phase 2
-- Package: reg_util_pkg
-- Purpose: Shared functions and overloading
-- Author: MANZI KEVIN | ID: 28242
-- ============================================

CREATE OR REPLACE PACKAGE reg_util_pkg AS

    -- Function 1: Convert score to letter grade
    FUNCTION letter_grade(
        p_score IN NUMBER
    ) RETURN VARCHAR2;

    -- Function 2: Round score to nearest 0.5
    FUNCTION round_score(
        p_score IN NUMBER
    ) RETURN NUMBER;

    -- Function 3: Get student name using student ID
    FUNCTION student_name(
        p_student_id IN NUMBER
    ) RETURN VARCHAR2;

    -- Function 4: Build student name from two parts
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name IN VARCHAR2
    ) RETURN VARCHAR2;

    -- Function 5: Calculate available seats using course ID
    FUNCTION seats_left(
        p_course_id IN NUMBER
    ) RETURN NUMBER;

    -- Function 6: Calculate available seats using course code
    FUNCTION seats_left(
        p_course_code IN VARCHAR2
    ) RETURN NUMBER;

    -- Function 7: Format amount in RWF
    FUNCTION format_rwf(
        p_amount IN NUMBER
    ) RETURN VARCHAR2;

END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    -- function 1: Convert score to letter grade
    FUNCTION letter_grade(p_score IN NUMBER)
    RETURN VARCHAR2 IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        ELSIF p_score >= 90 THEN
            RETURN 'A';
        ELSIF p_score >= 80 THEN
            RETURN 'B';
        ELSIF p_score >= 70 THEN
            RETURN 'C';
        ELSIF p_score >= 60 THEN
            RETURN 'D';
        ELSE
            RETURN 'F';
        END IF;
    END letter_grade;

    -- function 2: Round score to nearest 0.5
    FUNCTION round_score(p_score IN NUMBER)
    RETURN NUMBER IS
    BEGIN
        RETURN ROUND(p_score * 2) / 2;
    END round_score;

    -- function 3: Get student name using student ID
    FUNCTION student_name(p_student_id IN NUMBER)
    RETURN VARCHAR2 IS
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

    -- function 4: Build student name from two parts
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name IN VARCHAR2
    )
    RETURN VARCHAR2 IS
    BEGIN
        RETURN INITCAP(TRIM(p_first_name || ' ' || p_last_name));
    END student_name;

    -- function 5: Calculate available seats using course ID
    FUNCTION seats_left(p_course_id IN NUMBER)
    RETURN NUMBER IS
        v_max NUMBER;
        v_enrolled NUMBER;
    BEGIN
        SELECT max_students
        INTO v_max
        FROM courses
        WHERE course_id = p_course_id;

        SELECT COUNT(*)
        INTO v_enrolled
        FROM enrollments
        WHERE course_id = p_course_id
        AND status = 'Active';

        RETURN v_max - v_enrolled;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- Function 6: Calculate available seats using course code
    FUNCTION seats_left(p_course_code IN VARCHAR2)
    RETURN NUMBER IS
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

    -- Function 7: Format amount in RWF
    FUNCTION format_rwf(p_amount IN NUMBER)
    RETURN VARCHAR2 IS
    BEGIN
        RETURN 'RWF ' || TO_CHAR(
            p_amount,
            'FM999,999,999,990'
        );
    END format_rwf;


 -- Overloading Explanation:
    /* Oracle identifies the correct overloaded function by checking the number, order, and datatypes of the
    arguments passed when the function is called.
    For example, student_name uses NUMBER for a student ID and two VARCHAR2 parameters for first and last names.
    Similarly, seats_left uses NUMBER for a course ID and VARCHAR2 for a course code.
    Two functions with the same number of parameters and identical datatypes cannot be overloaded because Oracle would 
    not be able to distinguish which function to execute.*/
END reg_util_pkg;
/

   