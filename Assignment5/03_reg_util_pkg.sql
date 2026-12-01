-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : Shared utility functions for the
--           Registrar Module 2.0
-- Public  : letter_grade, round_score,
--           student_name, seats_left,
--           format_rwf
-- ===========================================

-- PACKAGE SPECIFICATION
CREATE OR REPLACE PACKAGE reg_util_pkg IS

    FUNCTION letter_grade(
        p_score IN NUMBER
    ) RETURN VARCHAR2;

    FUNCTION round_score(
        p_score IN NUMBER
    ) RETURN NUMBER;

    -- Version 1: student ID
    FUNCTION student_name(
        p_student_id IN NUMBER
    ) RETURN VARCHAR2;

    -- Version 2: first name and last name
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2;

    -- Version 1: course ID
    FUNCTION seats_left(
        p_course_id IN NUMBER
    ) RETURN NUMBER;

    -- Version 2: course code
    FUNCTION seats_left(
        p_course_code IN VARCHAR2
    ) RETURN NUMBER;

    FUNCTION format_rwf(
        p_amount IN NUMBER
    ) RETURN VARCHAR2;

    /*
      Oracle identifies the correct overloaded function
      using the number and data types of its parameters.
      Two functions with identical parameter signatures
      cannot be overloaded.
    */

END reg_util_pkg;
/

-- PACKAGE BODY
CREATE OR REPLACE PACKAGE BODY reg_util_pkg IS

    -- 1. Calculate letter grade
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


    -- 2. Round score to nearest 0.5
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


    -- 3. Find student name using student ID
    FUNCTION student_name(
        p_student_id IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_name VARCHAR2(200);
    BEGIN
        SELECT TRIM(first_name || ' ' || last_name)
        INTO v_name
        FROM students
        WHERE student_id = p_student_id;

        RETURN v_name;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;


    -- 4. Build student name using first and last name
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2
    IS
    BEGIN
        RETURN TRIM(
            INITCAP(TRIM(p_first_name)) || ' ' ||
            INITCAP(TRIM(p_last_name))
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

        -- Call the course ID version
        RETURN seats_left(v_course_id);

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;


    -- 7. Format amount in Rwandan francs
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
                'FM999G999G999G999G990',
                'NLS_NUMERIC_CHARACTERS = ''.,'''
            );

    END format_rwf;

END reg_util_pkg;
/


SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REG_UTIL_PKG'
ORDER BY object_type;


SELECT object_name || ' - ' ||
       object_type || ' - ' ||
       status AS package_check
FROM user_objects
WHERE object_name = 'REG_UTIL_PKG'
ORDER BY object_type;



-- ===========================================
-- TESTING REG_UTIL_PKG FUNCTIONS
-- ===========================================

-- ===========================================
-- TESTING REG_UTIL_PKG FUNCTIONS
-- ===========================================

SELECT
    s.student_id,

    -- Test student_name using student ID
    reg_util_pkg.student_name(s.student_id) AS name_by_id,

    -- Test student_name using first and last names
    reg_util_pkg.student_name(
        s.first_name,
        s.last_name
    ) AS name_by_parts,

    c.course_code,
    e.score,

    -- Test score rounding
    reg_util_pkg.round_score(e.score) AS rounded_score,

    -- Test letter grade
    reg_util_pkg.letter_grade(e.score) AS letter_grade,

    -- Test seats_left using course ID
    reg_util_pkg.seats_left(c.course_id) AS seats_by_id,

    -- Test seats_left using course code
    reg_util_pkg.seats_left(c.course_code) AS seats_by_code,

    -- Test RWF formatting
    reg_util_pkg.format_rwf(
        c.credits * 150000
    ) AS formatted_amount

FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
JOIN courses c
    ON e.course_id = c.course_id
WHERE ROWNUM <= 5;
