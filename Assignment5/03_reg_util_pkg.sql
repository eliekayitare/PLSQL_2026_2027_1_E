-- ============================================================================
-- PACKAGE: reg_util_pkg
-- Purpose: Shared read-only utility functions and overloaded helpers (R5, R6)
-- Public : letter_grade, round_score, student_name (by student_id / by
--          first_name & last_name), seats_left (by course_id / by
--          course_code), format_rwf
-- Author : Izere Umwali Christa | ID: 28285
-- ============================================================================
-- Overloading Explanation:
-- Oracle resolves overloaded subprograms at compile time based on the number of
-- parameters, their order, and their data types (for example, one NUMBER vs.
-- two VARCHAR2 parameters in student_name, or NUMBER vs. VARCHAR2 in
-- seats_left). Two versions that each accept a single NUMBER parameter have
-- identical parameter signatures and cannot be distinguished by type or count,
-- causing a compilation error (PLS-00307: too many declarations of '...'
-- match this call).
-- ============================================================================
CREATE OR REPLACE PACKAGE reg_util_pkg AS

    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2;

    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER;

    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2;

    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2;

    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER;

    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER;

    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2;

END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    -- Routine: letter_grade
    -- Params : p_score (IN NUMBER)
    -- Rules  : R6 (grade thresholds from reg_constants_pkg)
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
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

    -- Routine: round_score
    -- Params : p_score (IN NUMBER)
    -- Rules  : R5 (round score to nearest 0.5 using reg_constants_pkg.c_score_step)
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
        v_step NUMBER := reg_constants_pkg.c_score_step;
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN ROUND(p_score / v_step) * v_step;
    END round_score;

    -- Routine: student_name (by student_id)
    -- Params : p_student_id (IN NUMBER)
    -- Rules  : Returns proper-case full name or 'Unknown student'
    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS
        v_first_name students.first_name%TYPE;
        v_last_name  students.last_name%TYPE;
    BEGIN
        SELECT first_name, last_name
        INTO v_first_name, v_last_name
        FROM students
        WHERE student_id = p_student_id;

        RETURN TRIM(
            INITCAP(TRIM(NVL(v_first_name, ''))) || ' ' ||
            INITCAP(TRIM(NVL(v_last_name, '')))
        );
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;

    -- Routine: student_name (by first_name and last_name)
    -- Params : p_first_name (IN VARCHAR2), p_last_name (IN VARCHAR2)
    -- Rules  : Trims both inputs and returns proper-case full name
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2 IS
    BEGIN
        RETURN TRIM(
            INITCAP(TRIM(NVL(p_first_name, ''))) || ' ' ||
            INITCAP(TRIM(NVL(p_last_name, '')))
        );
    END student_name;

    -- Routine: seats_left (by course_id)
    -- Params : p_course_id (IN NUMBER)
    -- Rules  : R3 (max_students minus Active enrollments; NULL if missing)
    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS
        v_max_students courses.max_students%TYPE;
        v_active_cnt   NUMBER;
    BEGIN
        SELECT max_students
        INTO v_max_students
        FROM courses
        WHERE course_id = p_course_id;

        SELECT COUNT(*)
        INTO v_active_cnt
        FROM enrollments
        WHERE course_id = p_course_id
          AND status = reg_constants_pkg.c_status_active;

        RETURN v_max_students - v_active_cnt;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- Routine: seats_left (by course_code)
    -- Params : p_course_code (IN VARCHAR2)
    -- Rules  : R3 (looks up course_id and delegates to seats_left(NUMBER))
    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id
        INTO v_course_id
        FROM courses
        WHERE UPPER(TRIM(course_code)) = UPPER(TRIM(p_course_code));

        RETURN seats_left(v_course_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- Routine: format_rwf
    -- Params : p_amount (IN NUMBER)
    -- Rules  : R10 (formats amount as 'RWF 1,500,000')
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN 'RWF ' || TRIM(TO_CHAR(p_amount, '999,999,999,999'));
    END format_rwf;

END reg_util_pkg;
/

-- Proof query calling every function on real rows inside a single SELECT
SELECT
    s.student_id,
    reg_util_pkg.student_name(s.student_id) AS name_from_id,
    reg_util_pkg.student_name(s.first_name, s.last_name) AS name_from_parts,
    c.course_code,
    reg_util_pkg.seats_left(c.course_id) AS seats_by_id,
    reg_util_pkg.seats_left(c.course_code) AS seats_by_code,
    e.score AS raw_score,
    reg_util_pkg.round_score(e.score) AS rounded_score,
    reg_util_pkg.letter_grade(reg_util_pkg.round_score(e.score)) AS letter_grade,
    reg_util_pkg.format_rwf(c.credits * 150000) AS formatted_tuition
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
JOIN courses c ON e.course_id = c.course_id
WHERE ROWNUM <= 5;