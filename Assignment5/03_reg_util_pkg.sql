-- ===========================================
-- PACKAGE: reg_util_pkg
-- Purpose: Provide shared utility functions
-- Public: letter_grade, round_score,
-- student_name, seats_left, format_rwf
-- Author: Joshua Hirwa
-- ID: 28324
-- ===========================================

SET SERVEROUTPUT ON;
SET SQLBLANKLINES ON;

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
        p_last_name IN VARCHAR2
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



CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    -- Purpose: Convert a score into a letter grade
    -- Parameter: p_score
    -- Rule: R6
    FUNCTION letter_grade(
        p_score IN NUMBER
    ) RETURN VARCHAR2 IS
    BEGIN
        CASE
            WHEN p_score IS NULL THEN
                RETURN NULL;
            WHEN p_score >= reg_constants_pkg.c_grade_a THEN
                RETURN 'A';
            WHEN p_score >= reg_constants_pkg.c_grade_b THEN
                RETURN 'B';
            WHEN p_score >= reg_constants_pkg.c_grade_c THEN
                RETURN 'C';
            WHEN p_score >= reg_constants_pkg.c_grade_d THEN
                RETURN 'D';
            ELSE
                RETURN 'F';
        END CASE;
    END letter_grade;

    -- Purpose: Round a score to the nearest 0.5
    -- Parameter: p_score
    -- Rule: R5
    FUNCTION round_score(
        p_score IN NUMBER
    ) RETURN NUMBER IS
    BEGIN
        RETURN ROUND(
            p_score / reg_constants_pkg.c_rounding_step
        ) * reg_constants_pkg.c_rounding_step;
    END round_score;

    -- Purpose: Format a student's full name
    -- Parameters: p_first_name, p_last_name
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name IN VARCHAR2
    ) RETURN VARCHAR2 IS
    BEGIN
        RETURN INITCAP(
            TRIM(p_first_name) || ' ' || TRIM(p_last_name)
        );
    END student_name;

    -- Purpose: Find a student name using the ID
    -- Parameter: p_student_id
    FUNCTION student_name(
        p_student_id IN NUMBER
    ) RETURN VARCHAR2 IS
        v_first_name students.first_name%TYPE;
        v_last_name students.last_name%TYPE;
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

    -- Purpose: Calculate available course seats
    -- Parameter: p_course_id
    -- Rule: R3
    FUNCTION seats_left(
        p_course_id IN NUMBER
    ) RETURN NUMBER IS
        v_max_students NUMBER;
        v_enrolled NUMBER;
    BEGIN
        SELECT max_students INTO v_max_students
        FROM courses
        WHERE course_id = p_course_id;

        SELECT COUNT(*) INTO v_enrolled
        FROM enrollments
        WHERE course_id = p_course_id
        AND status = reg_constants_pkg.c_enrollment_active;

        RETURN v_max_students - v_enrolled;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- Purpose: Find available seats using course code
    -- Parameter: p_course_code
    -- Rule: R3
    FUNCTION seats_left(
        p_course_code IN VARCHAR2
    ) RETURN NUMBER IS
        v_course_id NUMBER;
    BEGIN
        SELECT course_id INTO v_course_id
        FROM courses
        WHERE course_code = p_course_code;

        RETURN seats_left(v_course_id);

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- Purpose: Format money in Rwandan francs
    -- Parameter: p_amount
    FUNCTION format_rwf(
        p_amount IN NUMBER
    ) RETURN VARCHAR2 IS
    BEGIN
        RETURN 'RWF ' || TO_CHAR(
            p_amount, 'FM999,999,999,999,990'
        );
    END format_rwf;

END reg_util_pkg;
/
SHOW ERRORS PACKAGE BODY reg_util_pkg;

-- Test all seven utility functions
SELECT e.enrollment_id,
    reg_util_pkg.letter_grade(e.score) AS letter_grade,
    reg_util_pkg.round_score(e.score) AS rounded_score,
    reg_util_pkg.student_name(s.student_id) AS name_by_id,
    reg_util_pkg.student_name(s.first_name, s.last_name) AS full_name,
    reg_util_pkg.seats_left(c.course_id) AS seats_by_id,
    reg_util_pkg.seats_left(c.course_code) AS seats_by_code,
    reg_util_pkg.format_rwf(c.credits * 150000) AS tuition
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id
WHERE e.enrollment_id BETWEEN 1 AND 5
ORDER BY e.enrollment_id;