-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : Provides shared utility functions
--           used by the Registrar Module.
-- Public  : letter_grade, round_score,
--           student_name, seats_left,
--           format_rwf.
-- Name  : Nelia Pius Okumu
-- ID      : 28215
-- ===========================================

CREATE OR REPLACE PACKAGE reg_util_pkg AS

    -- Return the letter grade for a score.
    FUNCTION letter_grade(
        p_score NUMBER
    ) RETURN VARCHAR2;

    -- Round a score to the nearest 0.5.
    FUNCTION round_score(
        p_score NUMBER
    ) RETURN NUMBER;

    -- Return a student's full name using the student ID.
    FUNCTION student_name(
        p_student_id NUMBER
    ) RETURN VARCHAR2;

    -- Overloaded version: build a student's name
    -- from first name and last name.
    FUNCTION student_name(
        p_first_name VARCHAR2,
        p_last_name  VARCHAR2
    ) RETURN VARCHAR2;

    -- Return seats remaining using course ID.
    FUNCTION seats_left(
        p_course_id NUMBER
    ) RETURN NUMBER;

    -- Overloaded version: return seats remaining
    -- using course code.
    FUNCTION seats_left(
        p_course_code VARCHAR2
    ) RETURN NUMBER;

    -- Format an amount as Rwandan Francs.
    FUNCTION format_rwf(
        p_amount NUMBER
    ) RETURN VARCHAR2;

END reg_util_pkg;
/

-- ===========================================
-- PACKAGE BODY : reg_util_pkg
-- Purpose      : Implements shared Registrar
--                Module utility functions.
-- ===========================================

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    -- -----------------------------------------
    -- FUNCTION : letter_grade
    -- Purpose  : Converts a score into a letter
    --            grade according to the module rules.
    -- Parameter: p_score - student's score.
    -- -----------------------------------------
    FUNCTION letter_grade(
        p_score NUMBER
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


    -- -----------------------------------------
    -- FUNCTION : round_score
    -- Purpose  : Rounds a score to the nearest
    --            0.5 using the module constant.
    -- Parameter: p_score - score to round.
    -- -----------------------------------------
    FUNCTION round_score(
        p_score NUMBER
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


    -- -----------------------------------------
    -- FUNCTION : student_name
    -- Purpose  : Returns the full name of a student
    --            using the student ID.
    -- Parameter: p_student_id - student ID.
    -- -----------------------------------------
    FUNCTION student_name(
        p_student_id NUMBER
    ) RETURN VARCHAR2
    IS
        v_first_name students.first_name%TYPE;
        v_last_name  students.last_name%TYPE;
    BEGIN
        SELECT first_name, last_name
        INTO v_first_name, v_last_name
        FROM students
        WHERE student_id = p_student_id;

        RETURN TRIM(v_first_name || ' ' || v_last_name);

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;


    -- -----------------------------------------
    -- FUNCTION : student_name
    -- Purpose  : Builds a student's full name from
    --            first name and last name.
    -- Parameters:
    --   p_first_name - first name.
    --   p_last_name  - last name.
    -- -----------------------------------------
    FUNCTION student_name(
        p_first_name VARCHAR2,
        p_last_name  VARCHAR2
    ) RETURN VARCHAR2
    IS
    BEGIN
        RETURN TRIM(
            INITCAP(
                NVL(p_first_name, '') || ' ' ||
                NVL(p_last_name, '')
            )
        );
    END student_name;


    -- -----------------------------------------
    -- FUNCTION : seats_left
    -- Purpose  : Calculates remaining seats for
    --            a course using its course ID.
    -- Parameter: p_course_id - course ID.
    -- -----------------------------------------
    FUNCTION seats_left(
        p_course_id NUMBER
    ) RETURN NUMBER
    IS
        v_seats NUMBER;
    BEGIN
        SELECT c.max_students
               - COUNT(
                   CASE
                       WHEN e.status =
                            reg_constants_pkg.c_status_active
                       THEN 1
                   END
                 )
        INTO v_seats
        FROM courses c
        LEFT JOIN enrollments e
            ON e.course_id = c.course_id
        WHERE c.course_id = p_course_id
        GROUP BY c.max_students;

        RETURN v_seats;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;


    -- -----------------------------------------
    -- FUNCTION : seats_left
    -- Purpose  : Calculates remaining seats using
    --            the course code.
    -- Parameter: p_course_code - course code.
    -- -----------------------------------------
    FUNCTION seats_left(
        p_course_code VARCHAR2
    ) RETURN NUMBER
    IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id
        INTO v_course_id
        FROM courses
        WHERE course_code = p_course_code;

        -- Call the first overloaded version so
        -- the seat calculation is not duplicated.
        RETURN seats_left(v_course_id);

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;


    -- -----------------------------------------
    -- FUNCTION : format_rwf
    -- Purpose  : Formats a numeric amount as
    --            Rwandan Francs.
    -- Parameter: p_amount - amount to format.
    -- -----------------------------------------
    FUNCTION format_rwf(
        p_amount NUMBER
    ) RETURN VARCHAR2
    IS
    BEGIN
        RETURN 'RWF ' ||
               TO_CHAR(
                   NVL(p_amount, 0),
                   'FM999G999G999G999G990',
                   'NLS_NUMERIC_CHARACTERS=''.,'''
               );
    END format_rwf;


END reg_util_pkg;
/

--Compile
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REG_UTIL_PKG';