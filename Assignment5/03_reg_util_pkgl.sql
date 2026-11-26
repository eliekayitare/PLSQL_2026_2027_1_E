
-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : Utility package specification
-- Contains: Reusable functions for grades,
-- score rounding, student names,
-- available seats, and RWF formatting
-- Public  : letter_grade, round_score,
--          student_name (2 versions),
--          seats_left (2 versions), format_rwf
-- Author  : [IRADUKUNDA Pacifique] | ID: [29752]
-- ===========================================

CREATE OR REPLACE PACKAGE reg_util_pkg AS

    -- Convert a score into a letter grade
    FUNCTION letter_grade(
        p_score IN NUMBER
    ) RETURN VARCHAR2;

    -- Round a score to the nearest 0.5
    FUNCTION round_score(
        p_score IN NUMBER
    ) RETURN NUMBER;

    -- Get a student's name using student ID
    FUNCTION student_name(
        p_student_id IN NUMBER
    ) RETURN VARCHAR2;

    -- Get a student's name using first and last name
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2;

    -- Find available seats using course ID
    FUNCTION seats_left(
        p_course_id IN NUMBER
    ) RETURN NUMBER;

    -- Find available seats using course code
    FUNCTION seats_left(
        p_course_code IN VARCHAR2
    ) RETURN NUMBER;

    -- Format an amount in Rwandan francs
    FUNCTION format_rwf(
        p_amount IN NUMBER
    ) RETURN VARCHAR2;

END reg_util_pkg;
/
-- ===========================================
-- PACKAGE BODY : reg_util_pkg
-- Purpose      : Implements reusable utility functions
-- Contains     : Grade calculation, score rounding,
--                student names, available seats,
--                and RWF formatting
-- Author       : [IRADUKUNDA Pacifique] | ID: [29752]
-- ===========================================

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    -- 1. Convert a score into a letter grade (R6)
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


    -- 2. Round a score to the nearest 0.5 (R5)
    FUNCTION round_score(
        p_score IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN ROUND(
            p_score / reg_constants_pkg.c_score_step
        ) * reg_constants_pkg.c_score_step;

    END round_score;


    -- 3. Get student name using student ID
    FUNCTION student_name(
        p_student_id IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_name VARCHAR2(101);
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


    -- 4. Get student name using first and last name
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


    -- 5. Calculate available seats using course ID
    FUNCTION seats_left(
        p_course_id IN NUMBER
    ) RETURN NUMBER
    IS
        v_seats NUMBER;
    BEGIN
        SELECT c.max_students - COUNT(e.enrollment_id)
        INTO v_seats
        FROM courses c
        LEFT JOIN enrollments e
            ON c.course_id = e.course_id
           AND e.status = reg_constants_pkg.c_enrollment_active
        WHERE c.course_id = p_course_id
        GROUP BY c.max_students;

        RETURN v_seats;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;


    -- 6. Calculate available seats using course code
    -- Calls the course ID version to avoid repeating the calculation.
    FUNCTION seats_left(
        p_course_code IN VARCHAR2
    ) RETURN NUMBER
    IS
        v_course_id NUMBER;
    BEGIN
        SELECT course_id
        INTO v_course_id
        FROM courses
        WHERE UPPER(TRIM(course_code)) =
              UPPER(TRIM(p_course_code));

        RETURN seats_left(v_course_id);

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;


    -- 7. Format an amount in Rwandan francs
    FUNCTION format_rwf(
        p_amount IN NUMBER
    ) RETURN VARCHAR2
    IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN 'RWF ' || TO_CHAR(
            p_amount,
            'FM999G999G999G990'
        );
    END format_rwf;


    /*
    OVERLOADING EXPLANATION:

    Oracle identifies which overloaded function to execute
    by examining the number and data types of its parameters.

    For example:
       student_name(1010)
    calls the version that accepts one NUMBER parameter.

       student_name('John', 'Doe')
    calls the version that accepts two VARCHAR2 parameters.

    Similarly, seats_left(103) calls the NUMBER version,
    while seats_left('CS202') calls the VARCHAR2 version.

    Two functions that both accept one NUMBER parameter
    cannot be overloaded because Oracle would not be able
    to distinguish between them when the function is called.
    The return type alone cannot distinguish overloaded functions.
    */

END reg_util_pkg;
/

-- Purpose: Test every public function in one SELECT

SELECT
    s.student_id,

    -- Test student_name overload 1: using student ID
    reg_util_pkg.student_name(s.student_id) AS name_by_id,

    -- Test student_name overload 2: using first and last names
    reg_util_pkg.student_name(
        s.first_name,
        s.last_name
    ) AS name_by_parts,

    c.course_id,
    c.course_code,

    -- Test seats_left overload 1: using course ID
    reg_util_pkg.seats_left(c.course_id) AS seats_by_id,

    -- Test seats_left overload 2: using course code
    reg_util_pkg.seats_left(c.course_code) AS seats_by_code,

    e.score AS original_score,

    -- Test letter_grade
    reg_util_pkg.letter_grade(e.score) AS letter_grade,

    -- Test round_score
    reg_util_pkg.round_score(e.score) AS rounded_score,

    -- Test format_rwf
    reg_util_pkg.format_rwf(
        NVL(c.credits, 0) * 150000
    ) AS formatted_tuition

FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
JOIN courses c
    ON e.course_id = c.course_id

WHERE ROWNUM <= 5;