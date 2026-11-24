
-- ============================================================
-- PACKAGE : reg_util_pkg
-- Purpose : Provides shared utility functions for the
--           Registrar Module 2.0.
-- Public  : letter_grade, round_score, student_name (2 versions),
--           seats_left (2 versions), format_rwf.
-- Author  : [NSHIZIRUNGU SHEMA CHRISTIAN]
-- ID      : [29684]
-- ============================================================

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

END;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS
    -- --------------------------------------------------------
    -- FUNCTION : letter_grade
    -- Purpose  : Converts a score into a letter grade.
    -- Parameter: p_score - student's score.
    -- Rules    : R6.
    -- --------------------------------------------------------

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

    END;
    -- --------------------------------------------------------
    -- FUNCTION : round_score
    -- Purpose  : Rounds a score to the nearest 0.5.
    -- Parameter: p_score - original score.
    -- Rule     : R5.
    -- --------------------------------------------------------

    FUNCTION round_score(
        p_score IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN

        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN ROUND(
            p_score / reg_constants_pkg.c_score_rounding_step
        ) * reg_constants_pkg.c_score_rounding_step;

    END;
    -- --------------------------------------------------------
    -- FUNCTION : student_name (VERSION 1)
    -- Purpose  : Finds a student's full name using student ID.
    -- Parameter: p_student_id - student's unique ID.
    -- Returns  : Full name or 'Unknown student'.
    -- --------------------------------------------------------

    FUNCTION student_name(
        p_student_id IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_first_name STUDENTS.first_name%TYPE;
        v_last_name  STUDENTS.last_name%TYPE;

    BEGIN

        SELECT first_name, last_name
        INTO v_first_name, v_last_name
        FROM STUDENTS
        WHERE student_id = p_student_id;

        RETURN student_name(v_first_name, v_last_name);

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';

    END;


    -- --------------------------------------------------------
    -- FUNCTION : student_name (VERSION 2)
    -- Purpose  : Builds a full name from first and last name.
    -- Parameters:
    --   p_first_name - student's first name.
    --   p_last_name  - student's last name.
    -- Returns  : Trimmed name in proper case.
    -- --------------------------------------------------------

    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2
    IS
    BEGIN

        RETURN INITCAP(
            TRIM(
                NVL(p_first_name, '') || ' ' ||
                NVL(p_last_name, '')
            )
        );

    END;


    -- --------------------------------------------------------
    -- FUNCTION : seats_left (VERSION 1)
    -- Purpose  : Calculates remaining seats using course ID.
    -- Parameter: p_course_id - course's unique ID.
    -- Returns  : Maximum seats minus Active enrollments.
    --            NULL when course does not exist.
    -- Rule     : R3.
    -- --------------------------------------------------------

    FUNCTION seats_left(
        p_course_id IN NUMBER
    ) RETURN NUMBER
    IS
        v_seats_left NUMBER;

    BEGIN

        SELECT
            c.max_students - COUNT(e.course_id)
        INTO v_seats_left

        FROM COURSES c

        LEFT JOIN ENROLLMENTS e
            ON c.course_id = e.course_id
            AND e.status = reg_constants_pkg.c_status_active

        WHERE c.course_id = p_course_id

        GROUP BY c.max_students;

        RETURN v_seats_left;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;

    END;


    -- --------------------------------------------------------
    -- FUNCTION : seats_left (VERSION 2)
    -- Purpose  : Calculates remaining seats using course code.
    -- Parameter: p_course_code - course code, e.g. CS202.
    -- Returns  : Remaining seats.
    -- Important: Calls seats_left VERSION 1 to avoid
    --            repeating the calculation.
    -- Rule     : R3.
    -- --------------------------------------------------------

    FUNCTION seats_left(
        p_course_code IN VARCHAR2
    ) RETURN NUMBER
    IS
        v_course_id COURSES.course_id%TYPE;

    BEGIN

        SELECT course_id
        INTO v_course_id
        FROM COURSES
        WHERE course_code = p_course_code;

        -- Reuse VERSION 1 instead of repeating the calculation.
        RETURN seats_left(v_course_id);

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;

    END;
    -- --------------------------------------------------------
    -- FUNCTION : format_rwf
    -- Purpose  : Formats a number as Rwandan Francs.
    -- Parameter: p_amount - amount to format.
    -- Returns  : Formatted currency text.
    -- --------------------------------------------------------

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


END;
/

-- ============================================================
-- CHECK PACKAGE COMPILATION
-- ============================================================

SHOW ERRORS PACKAGE reg_util_pkg;

SHOW ERRORS PACKAGE BODY reg_util_pkg;


-- ============================================================
-- TEST : REG_UTIL_PKG
-- Purpose: Test all seven public function versions.
-- ============================================================

SELECT
    s.student_id,

    c.course_code,

    e.score,

    reg_util_pkg.letter_grade(e.score) AS letter_grade,

    reg_util_pkg.round_score(e.score) AS rounded_score,

    reg_util_pkg.student_name(s.student_id) AS name_by_id,

    reg_util_pkg.student_name(
        s.first_name,
        s.last_name
    ) AS name_by_parts,

    reg_util_pkg.seats_left(c.course_id) AS seats_by_id,

    reg_util_pkg.seats_left(c.course_code) AS seats_by_code,

    reg_util_pkg.format_rwf(
    c.credits * 150000
) AS formatted_tuition

FROM STUDENTS s

JOIN ENROLLMENTS e
    ON s.student_id = e.student_id

JOIN COURSES c
    ON e.course_id = c.course_id

WHERE ROWNUM <= 10;

