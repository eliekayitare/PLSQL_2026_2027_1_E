
-- ===========================================
-- PACKAGE: reg_util_pkg
-- Purpose: Shared utility functions for the
--          Registrar Module
-- Public : letter_grade, round_score,
--          student_name (2 versions),
--          seats_left (2 versions), format_rwf
-- Author : Isaro Rubagumya Roxane | ID: 28762
-- ===========================================

CREATE OR REPLACE PACKAGE reg_util_pkg AS

    -- Returns the letter grade for a score.
    FUNCTION letter_grade(
        p_score IN NUMBER
    ) RETURN VARCHAR2;

    -- Rounds a score to the nearest 0.5.
    FUNCTION round_score(
        p_score IN NUMBER
    ) RETURN NUMBER;

    -- Returns a student's name using their ID.
    FUNCTION student_name(
        p_student_id IN NUMBER
    ) RETURN VARCHAR2;

    -- Builds a properly formatted name from two parts.
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name IN VARCHAR2
    ) RETURN VARCHAR2;

    -- Returns available seats using a course ID.
    FUNCTION seats_left(
        p_course_id IN NUMBER
    ) RETURN NUMBER;

    -- Returns available seats using a course code.
    FUNCTION seats_left(
        p_course_code IN VARCHAR2
    ) RETURN NUMBER;

    -- Formats an amount as Rwandan francs.
    FUNCTION format_rwf(
        p_amount IN NUMBER
    ) RETURN VARCHAR2;

END reg_util_pkg;
/

-- ===========================================
-- PACKAGE BODY: reg_util_pkg
-- Purpose: Implement shared utility functions
-- ===========================================

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    -- ---------------------------------------
    -- Function: letter_grade
    -- Purpose : Converts a score into a grade.
    -- Parameter: p_score - student's score
    -- Rule    : R6
    -- ---------------------------------------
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


    -- ---------------------------------------
    -- Function: round_score
    -- Purpose : Rounds a score to nearest 0.5.
    -- Parameter: p_score - original score
    -- Rule    : R5
    -- ---------------------------------------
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


    -- ---------------------------------------
    -- Function: student_name (version 1)
    -- Purpose : Finds a student's full name.
    -- Parameter: p_student_id - student ID
    -- Returns : 'Unknown student' if not found.
    -- ---------------------------------------
    FUNCTION student_name(
        p_student_id IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_full_name VARCHAR2(120);
    BEGIN
        SELECT TRIM(first_name || ' ' || last_name)
        INTO v_full_name
        FROM students
        WHERE student_id = p_student_id;

        RETURN v_full_name;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;


    -- ---------------------------------------
    -- Function: student_name (version 2)
    -- Purpose : Builds a properly formatted name.
    -- Parameters: p_first_name, p_last_name
    -- ---------------------------------------
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name IN VARCHAR2
    ) RETURN VARCHAR2
    IS
    BEGIN
        RETURN INITCAP(
            TRIM(p_first_name || ' ' || p_last_name)
        );
    END student_name;


    -- ---------------------------------------
    -- Function: seats_left (version 1)
    -- Purpose : Calculates seats using course ID.
    -- Parameter: p_course_id - course ID
    -- Returns : NULL if course does not exist.
    -- ---------------------------------------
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
          AND status = reg_constants_pkg.c_enrollment_status_active;

        RETURN v_max_students - v_active_count;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;


    -- ---------------------------------------
    -- Function: seats_left (version 2)
    -- Purpose : Finds available seats by code.
    -- Parameter: p_course_code - course code
    -- Note    : Calls the course ID version.
    -- ---------------------------------------
    FUNCTION seats_left(
        p_course_code IN VARCHAR2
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


    -- ---------------------------------------
    -- Function: format_rwf
    -- Purpose : Formats an amount in RWF.
    -- Parameter: p_amount - amount to format
    -- ---------------------------------------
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
    'FM999G999G999G999G990',
    'NLS_NUMERIC_CHARACTERS=''.,'''
);
    END format_rwf;

END reg_util_pkg;
/
// VERIFICATION //
SELECT
    s.student_id,
    reg_util_pkg.student_name(s.student_id) AS full_name,
    reg_util_pkg.student_name(
        s.first_name, s.last_name
    ) AS formatted_name,
    reg_util_pkg.letter_grade(e.score) AS letter_grade,
    reg_util_pkg.round_score(e.score) AS rounded_score,
    reg_util_pkg.seats_left(c.course_id) AS seats_by_id,
    reg_util_pkg.seats_left(c.course_code) AS seats_by_code,
    reg_util_pkg.format_rwf(150000) AS tuition_format
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
JOIN courses c
    ON e.course_id = c.course_id
WHERE ROWNUM <= 10;