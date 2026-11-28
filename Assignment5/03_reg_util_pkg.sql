-- =====================================================================
-- PACKAGE: reg_util_pkg
-- Purpose: Shared utility functions for grades, score rounding, student
--          names, course seat availability, and RWF currency formatting
-- Public : letter_grade, round_score, student_name (2 overloads),
--          seats_left (2 overloads), format_rwf
-- Author : [SHEMA CEDRIC]  ID: [29545]
-- =====================================================================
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
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2;

    -- Routine: seats_left (v1) | Params: p_course_id IN NUMBER | Rules: R3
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

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

  -----------------------------------------------------------
    -- FUNCTION : letter_grade
    -- Purpose  : Converts a score into a letter grade.
    -- Parameter: p_score - student's score.
    -- Rules    : R6.
    -- --------------------------------------------------------
    FUNCTION letter_grade (
        p_score IN NUMBER
    ) RETURN VARCHAR2 IS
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

 -- --------------------------------------------------------
    -- FUNCTION : round_score
    -- Purpose  : Rounds a score to the nearest 0.5.
    -- Parameter: p_score - original score.
    -- Rule     : R5.
    -- --------------------------------------------------------
    
    FUNCTION round_score (
        p_score IN NUMBER
    ) RETURN NUMBER IS
        v_factor NUMBER := 1 / reg_constants_pkg.c_round_step;
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN ROUND(p_score * v_factor) / v_factor;
    END round_score;

    -- --------------------------------------------------------
    -- FUNCTION : student_name (VERSION 1)
    -- Purpose  : Finds a student's full name using student ID.
    -- Parameter: p_student_id - student's unique ID.
    -- Returns  : Full name or 'Unknown student'.
    -- --------------------------------------------------------
    
    FUNCTION student_name (
        p_student_id IN NUMBER
    ) RETURN VARCHAR2 IS
        v_first students.first_name%TYPE;
        v_last  students.last_name%TYPE;
    BEGIN
        SELECT first_name, last_name
        INTO v_first, v_last
        FROM students
        WHERE student_id = p_student_id;

        RETURN student_name(v_first, v_last);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;

    -- --------------------------------------------------------
    -- FUNCTION : student_name (VERSION 2)
    -- Purpose  : Builds a full name from first and last name.
    -- Parameters:
    --   p_first_name - student's first name.
    --   p_last_name  - student's last name.
    -- Returns  : Trimmed name in proper case.
    -- --------------------------------------------------------
    
    FUNCTION student_name (
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2 IS
        v_full VARCHAR2(200);
    BEGIN
        v_full := TRIM(INITCAP(NVL(TRIM(p_first_name), '')) || ' ' || INITCAP(NVL(TRIM(p_last_name), '')));
        IF v_full IS NULL THEN
            RETURN 'Unknown student';
        END IF;
        RETURN v_full;
    END student_name;

   -- --------------------------------------------------------
    -- FUNCTION : seats_left (VERSION 1)
    -- Purpose  : Calculates remaining seats using course ID.
    -- Parameter: p_course_id - course's unique ID.
    -- Returns  : Maximum seats minus Active enrollments.
    --            NULL when course does not exist.
    -- Rule     : R3.
    -- --------------------------------------------------------

    FUNCTION seats_left (
        p_course_id IN NUMBER
    ) RETURN NUMBER IS
        v_max    courses.max_students%TYPE;
        v_active NUMBER;
    BEGIN
        SELECT max_students
        INTO v_max
        FROM courses
        WHERE course_id = p_course_id;

        SELECT COUNT(*)
        INTO v_active
        FROM enrollments
        WHERE course_id = p_course_id
          AND status = reg_constants_pkg.c_status_active;

        RETURN v_max - v_active;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

     -- --------------------------------------------------------
    -- FUNCTION : seats_left (VERSION 1)
    -- Purpose  : Calculates remaining seats using course ID.
    -- Parameter: p_course_id - course's unique ID.
    -- Returns  : Maximum seats minus Active enrollments.
    --            NULL when course does not exist.
    -- Rule     : R3.
    -- --------------------------------------------------------
    FUNCTION seats_left (
        p_course_code IN VARCHAR2
    ) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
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

       -- --------------------------------------------------------
    -- FUNCTION : seats_left (VERSION 2)
    -- Purpose  : Calculates remaining seats using course code.
    -- Parameter: p_course_code - course code, e.g. CS202.
    -- Returns  : Remaining seats.
    -- Important: Calls seats_left VERSION 1 to avoid
    --            repeating the calculation.
    -- Rule     : R3.
    -- --------------------------------------------------------
    
    FUNCTION format_rwf (
        p_amount IN NUMBER
    ) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN 'RWF ' || TO_CHAR(ROUND(p_amount), 'FM999,999,999,999');
    END format_rwf;

END reg_util_pkg;
/

-- ============================================================
-- TEST : REG_UTIL_PKG
-- Purpose: Test all seven public function versions.
-- ============================================================

SELECT
    s.student_id,
    reg_util_pkg.student_name(s.student_id) AS name_by_id,
    reg_util_pkg.student_name(s.first_name, s.last_name) AS name_by_parts,
    c.course_code,
    reg_util_pkg.seats_left(c.course_id) AS seats_by_id,
    reg_util_pkg.seats_left(c.course_code) AS seats_by_code,
    e.score AS raw_score,
    reg_util_pkg.round_score(e.score) AS rounded_score,
    reg_util_pkg.letter_grade(reg_util_pkg.round_score(e.score)) AS calc_grade,
    reg_util_pkg.format_rwf(c.credits * reg_constants_pkg.c_tuition_per_cr) AS course_tuition
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id
WHERE ROWNUM <= 5;
-- ============================================================
-- END OF PHASE 2
-- ============================================================