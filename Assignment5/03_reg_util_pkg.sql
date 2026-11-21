
-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : Shared utility functions for grades,
--           score rounding, student names, seats
--           availability and RWF formatting.
-- Public  : letter_grade, round_score,
--           student_name (2 versions),
--           seats_left (2 versions), format_rwf
-- Author  : Umuhoza Chanisse | ID: 27769
-- ===========================================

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

-- ============================================================
-- PACKAGE BODY
-- ============================================================

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    -- --------------------------------------------------------
    -- FUNCTION : letter_grade
    -- Purpose  : Converts a numeric score into a letter grade.
    -- Parameters:
    --   p_score - The student's numeric score.
    -- Rules    : R6 - A >= 90, B >= 80, C >= 70,
    --                 D >= 60, otherwise F.
    --             Returns NULL when the score is NULL.
    -- --------------------------------------------------------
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


    -- --------------------------------------------------------
    -- FUNCTION : round_score
    -- Purpose  : Rounds a score to the nearest 0.5.
    -- Parameters:
    --   p_score - The original numeric score.
    -- Rules    : R5 - Uses the rounding step defined in
    --                  reg_constants_pkg.
    --             Returns NULL when the score is NULL.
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
            p_score / reg_constants_pkg.c_rounding_step
        ) * reg_constants_pkg.c_rounding_step;

    END round_score;


    -- --------------------------------------------------------
    -- FUNCTION : student_name (version 1)
    -- Purpose  : Retrieves a student's full name using ID.
    -- Parameters:
    --   p_student_id - The student's unique ID.
    -- Rules    : Returns first and last name.
    --             Returns 'Unknown student' if not found.
    -- --------------------------------------------------------
    FUNCTION student_name(
        p_student_id IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_full_name VARCHAR2(200);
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


    -- --------------------------------------------------------
    -- FUNCTION : student_name (version 2)
    -- Purpose  : Builds a full name from two name parts.
    -- Parameters:
    --   p_first_name - The student's first name.
    --   p_last_name  - The student's last name.
    -- Rules    : Trims spaces and converts the name to
    --             proper case.
    -- --------------------------------------------------------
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


    -- --------------------------------------------------------
    -- FUNCTION : seats_left (version 1)
    -- Purpose  : Calculates available seats using course ID.
    -- Parameters:
    --   p_course_id - The course's unique ID.
    -- Rules    : Returns maximum students minus Active
    --             enrollments. Returns NULL if course
    --             does not exist.
    -- --------------------------------------------------------
    FUNCTION seats_left(
        p_course_id IN NUMBER
    ) RETURN NUMBER
    IS
        v_available_seats NUMBER;
    BEGIN
        SELECT c.max_students - COUNT(e.enrollment_id)
        INTO v_available_seats
        FROM courses c
        LEFT JOIN enrollments e
            ON e.course_id = c.course_id
           AND e.status =
               reg_constants_pkg.c_enrollment_status_active
        WHERE c.course_id = p_course_id
        GROUP BY c.max_students;

        RETURN v_available_seats;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;


    -- --------------------------------------------------------
    -- FUNCTION : seats_left (version 2)
    -- Purpose  : Calculates available seats using course code.
    -- Parameters:
    --   p_course_code - The course's unique code.
    -- Rules    : Finds the course ID and calls version 1.
    --             Does not repeat the seat calculation.
    --             Returns NULL if course does not exist.
    -- --------------------------------------------------------
    FUNCTION seats_left(
        p_course_code IN VARCHAR2
    ) RETURN NUMBER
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


    -- --------------------------------------------------------
    -- FUNCTION : format_rwf
    -- Purpose  : Formats a numeric amount as RWF currency.
    -- Parameters:
    --   p_amount - The numeric amount to format.
    -- Rules    : Displays the RWF prefix and thousands
    --             separators. Returns NULL for NULL input.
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

END reg_util_pkg;
/

-- ============================================================
-- OVERLOADING EXPLANATION
-- ============================================================

-- Oracle identifies an overloaded function by its name
-- and the number, order and data types of its parameters.
--
-- student_name(NUMBER) retrieves a name using student ID.
-- student_name(VARCHAR2, VARCHAR2) builds a name from
-- first name and last name.
--
-- seats_left(NUMBER) calculates seats using course ID.
-- seats_left(VARCHAR2) calculates seats using course code.
--
-- Two versions with the same name and identical parameter
-- signatures cannot be overloaded. For example, two functions
-- both named student_name with one NUMBER parameter would
-- have identical signatures, so Oracle could not distinguish
-- which version should execute.


-- ============================================================
-- COMPILATION VERIFICATION
-- ============================================================


SELECT
    s.student_id,

    -- student_name version 1
    reg_util_pkg.student_name(s.student_id)
        AS name_by_id,

    -- student_name version 2
    reg_util_pkg.student_name(
        s.first_name,
        s.last_name
    ) AS name_by_parts,

    c.course_id,
    c.course_code,

    -- letter_grade
    reg_util_pkg.letter_grade(e.score)
        AS letter_grade,

    -- round_score
    reg_util_pkg.round_score(e.score)
        AS rounded_score,

    -- seats_left version 1
    reg_util_pkg.seats_left(c.course_id)
        AS seats_by_id,

    -- seats_left version 2
    reg_util_pkg.seats_left(c.course_code)
        AS seats_by_code,

    -- format_rwf
    reg_util_pkg.format_rwf(
        c.credits * 150000
    ) AS course_tuition

FROM students s
JOIN enrollments e
    ON e.student_id = s.student_id
JOIN courses c
    ON c.course_id = e.course_id
WHERE ROWNUM <= 10;
