-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : Shared read-only utility functions,
--           overloading, and formatting (R5, R6, R10)
-- Public  : letter_grade, round_score,
--           student_name (2 versions),
--           seats_left (2 versions), format_rwf
-- Author  : SEBATWARE Bonny | ID: 28321
-- ===========================================


CREATE OR REPLACE PACKAGE reg_util_pkg AS
FUNCTION letter_grade(
        p_score IN NUMBER
    ) 
    RETURN VARCHAR2;

FUNCTION round_score(
        p_score IN NUMBER
    ) 
 RETURN NUMBER;

FUNCTION student_name(
        p_student_id IN NUMBER
    ) 
    RETURN VARCHAR2;
FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) 
RETURN VARCHAR2;

    FUNCTION seats_left(
        p_course_id IN NUMBER
    ) 
    
RETURN NUMBER;

 FUNCTION seats_left(
        p_course_code IN VARCHAR2
    ) 
    
RETURN NUMBER;
FUNCTION format_rwf(
        p_amount IN NUMBER
    ) 
    
 RETURN VARCHAR2;

END reg_util_pkg;
/


CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

     -- ========================================================================
    -- Function: letter_grade
    -- Purpose : Converts a numeric score into a letter grade (Rule R6)
    -- Params  : p_score (IN NUMBER) -> RETURN VARCHAR2
    -- Rules   : R6 (using reg_constants_pkg grade bounds)
    -- ========================================================================
    FUNCTION letter_grade(
        p_score IN NUMBER
    ) RETURN VARCHAR2 IS
    BEGIN
    IF p_score IS NULL THEN
        RETURN NULL;
    END IF;
    RETURN CASE
        WHEN p_score >= reg_constants_pkg.c_grade_a_min THEN 'A'
        WHEN p_score >= reg_constants_pkg.c_grade_b_min THEN 'B'
        WHEN p_score >= reg_constants_pkg.c_grade_c_min THEN 'C'
        WHEN p_score >= reg_constants_pkg.c_grade_d_min THEN 'D'
        ELSE 'F'
    END;
    END letter_grade;

    -- ========================================================================
    -- Function: round_score
    -- Purpose : Rounds a numeric score to the nearest step (Rule R5)
    -- Params  : p_score (IN NUMBER) -> RETURN NUMBER
    -- Rules   : R5 (using reg_constants_pkg.c_score_round_step)
    -- ========================================================================
    FUNCTION round_score(
        p_score IN NUMBER
    ) RETURN NUMBER IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN ROUND(p_score / reg_constants_pkg.c_score_round_step)
               * reg_constants_pkg.c_score_round_step;
    END round_score;

    -- ========================================================================
    -- Function: student_name (by student_id)
    -- Purpose : Returns formatted student name or 'Unknown student'
    -- Params  : p_student_id (IN NUMBER) -> RETURN VARCHAR2
    -- Rules   : Read-only lookup delegating formatting to 2-arg student_name
    -- ========================================================================
    FUNCTION student_name(
        p_student_id IN NUMBER
    ) RETURN VARCHAR2 IS
        v_first_name students.first_name%TYPE;
        v_last_name  students.last_name%TYPE;
    BEGIN
        IF p_student_id IS NULL THEN
            RETURN 'Unknown student';
        END IF;

        SELECT first_name, last_name
          INTO v_first_name, v_last_name
          FROM students
         WHERE student_id = p_student_id;

        RETURN student_name(v_first_name, v_last_name);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;

    -- ========================================================================
    -- Function: student_name (from first and last name)
    -- Purpose : Builds trimmed, proper-cased full name from two parts
    -- Params  : p_first_name (IN VARCHAR2), p_last_name (IN VARCHAR2) -> RETURN VARCHAR2
    -- Rules   : Trimmed and proper-cased output
    -- ========================================================================
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2 IS
        v_full_name VARCHAR2(200);
    BEGIN
        v_full_name := TRIM(
            INITCAP(TRIM(NVL(p_first_name, ''))) || ' ' ||
            INITCAP(TRIM(NVL(p_last_name, '')))
        );

        IF v_full_name IS NULL THEN
            RETURN 'Unknown student';
        END IF;

        RETURN v_full_name;
    END student_name;

    -- ========================================================================
    -- Function: seats_left (by course_id)
    -- Purpose : Calculates remaining seats for active enrollments
    -- Params  : p_course_id (IN NUMBER) -> RETURN NUMBER
    -- Rules   : R3 (using reg_constants_pkg.c_status_active)
    -- ========================================================================
    FUNCTION seats_left(
        p_course_id IN NUMBER
    ) RETURN NUMBER IS
        v_max_students NUMBER;
        v_active_cnt   NUMBER;
    BEGIN
        IF p_course_id IS NULL THEN
            RETURN NULL;
        END IF;

        BEGIN
            SELECT max_students
              INTO v_max_students
              FROM courses
             WHERE course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN NULL;
        END;

        IF v_max_students IS NULL THEN
            RETURN NULL;
        END IF;

        SELECT COUNT(*)
          INTO v_active_cnt
          FROM enrollments
         WHERE course_id = p_course_id
           AND status    = reg_constants_pkg.c_status_active;

        RETURN v_max_students - v_active_cnt;
    END seats_left;

    -- ========================================================================
    -- Function: seats_left (by course_code)
    -- Purpose : Finds course_id by course_code and calls seats_left(NUMBER)
    -- Params  : p_course_code (IN VARCHAR2) -> RETURN NUMBER
    -- Rules   : R3 (delegates to seats_left(p_course_id))
    -- ========================================================================
    FUNCTION seats_left(
        p_course_code IN VARCHAR2
    ) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        IF p_course_code IS NULL OR TRIM(p_course_code) IS NULL THEN
            RETURN NULL;
        END IF;

        BEGIN
            SELECT course_id
              INTO v_course_id
              FROM courses
             WHERE UPPER(TRIM(course_code)) = UPPER(TRIM(p_course_code));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN NULL;
        END;

        RETURN seats_left(v_course_id);
    END seats_left;

    -- ========================================================================
    -- Function: format_rwf
    -- Purpose : Formats a numeric amount as RWF currency string
    -- Params  : p_amount (IN NUMBER) -> RETURN VARCHAR2
    -- Rules   : R10 formatting helper
    -- ========================================================================
    FUNCTION format_rwf(
        p_amount IN NUMBER
    ) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN 'RWF ' || TO_CHAR(p_amount, 'FM999,999,999,990');
    END format_rwf;

END reg_util_pkg;
/

-- proof Query

SELECT e.enrollment_id,
reg_util_pkg.student_name(e.student_id)                      AS name_by_id,
reg_util_pkg.student_name(s.first_name, s.last_name)         AS name_by_parts,
c.course_code,
reg_util_pkg.seats_left(c.course_id)                         AS seats_by_id,
reg_util_pkg.seats_left(c.course_code)                       AS seats_by_code,
e.score                                                      AS raw_score,
reg_util_pkg.round_score(e.score)                            AS rounded_score,
reg_util_pkg.letter_grade(reg_util_pkg.round_score(e.score)) AS calc_grade,
reg_util_pkg.format_rwf(NVL(c.credits, 0) * 150000)          AS course_tuition_fmt
  FROM enrollments e
  JOIN students s
    ON e.student_id = s.student_id
  JOIN courses c
    ON e.course_id = c.course_id
 WHERE ROWNUM <= 5;
 