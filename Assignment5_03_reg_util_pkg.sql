-- ============================================================================
-- PACKAGE : reg_util_pkg
-- Purpose : Pure, SQL-callable utility functions for grading, score rounding,
--           student name formatting, seat availability, and RWF currency
--           formatting (Rules R3, R5, R6, R10).
-- Public  : letter_grade, round_score, student_name (2 overloads),
--           seats_left (2 overloads), format_rwf
-- Author  : Charles IRADUKUNDA | ID: 2025SEN115
-- ============================================================================

CREATE OR REPLACE PACKAGE reg_util_pkg AS

    -- Return letter grade (A-F) per Rule R6, or NULL if p_score is NULL
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2;

    -- Round score to nearest 0.5 per Rule R5
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER;

    -- Overload 1: Lookup student by ID and return formatted full name or 'Unknown student'
    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2;

    -- Overload 2: Format provided first and last names (trimmed + proper case)
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2;

    -- Overload 1: Calculate remaining seats by course_id (NULL if course not found)
    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER;

    -- Overload 2: Calculate remaining seats by course_code (delegates to Overload 1)
    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER;

    -- Format numeric amount as 'RWF 1,500,000'
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2;

END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    /* ------------------------------------------------------------------------
       HOW ORACLE RESOLVES OVERLOADED CALLS:
       Oracle matches a call to the right overloaded version at compile time
       by comparing the number of arguments, their order, and their parameter
       data type families (e.g., NUMBER vs. VARCHAR2).
       - student_name(1001) passes 1 NUMBER -> resolves to Overload 1.
       - student_name('Jean', 'Mugenzi') passes 2 VARCHAR2s -> Overload 2.
       - seats_left(103) passes 1 NUMBER -> Overload 1; seats_left('CS202')
         passes 1 VARCHAR2 -> Overload 2.
       Two versions that both take a single NUMBER parameter would fail to
       compile (PLS-00307: too many declarations of '...' match this call)
       because Oracle could not tell them apart when called with a number.
       ------------------------------------------------------------------------ */

    -- ========================================================================
    -- Function : letter_grade
    -- Purpose  : Maps a numeric score to a letter grade (Rule R6).
    -- Params   : p_score IN NUMBER
    -- Rules    : R6 (90+ A, 80-<90 B, 70-<80 C, 60-<70 D, <60 F; NULL -> NULL)
    -- ========================================================================
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        ELSIF p_score >= reg_constants_pkg.c_grade_a_min THEN
            RETURN reg_constants_pkg.c_grade_a;
        ELSIF p_score >= reg_constants_pkg.c_grade_b_min THEN
            RETURN reg_constants_pkg.c_grade_b;
        ELSIF p_score >= reg_constants_pkg.c_grade_c_min THEN
            RETURN reg_constants_pkg.c_grade_c;
        ELSIF p_score >= reg_constants_pkg.c_grade_d_min THEN
            RETURN reg_constants_pkg.c_grade_d;
        ELSE
            RETURN reg_constants_pkg.c_grade_f;
        END IF;
    END letter_grade;

    -- ========================================================================
    -- Function : round_score
    -- Purpose  : Rounds a score to the nearest 0.5 step (Rule R5).
    -- Params   : p_score IN NUMBER
    -- Rules    : R5 (ROUND(p_score / 0.5) * 0.5)
    -- ========================================================================
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN ROUND(p_score / reg_constants_pkg.c_score_round_step)
               * reg_constants_pkg.c_score_round_step;
    END round_score;

    -- ========================================================================
    -- Function : student_name (Overload 1 - by student_id)
    -- Purpose  : Retrieves and formats a student's full name from STUDENTS.
    -- Params   : p_student_id IN NUMBER
    -- Rules    : Returns 'Unknown student' when ID does not exist.
    -- ========================================================================
    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS
        v_first_name students.first_name%TYPE;
        v_last_name  students.last_name%TYPE;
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

    -- ========================================================================
    -- Function : student_name (Overload 2 - by first and last name)
    -- Purpose  : Trims whitespace and converts first & last name to proper case.
    -- Params   : p_first_name IN VARCHAR2, p_last_name IN VARCHAR2
    -- Rules    : Uses INITCAP and TRIM.
    -- ========================================================================
    FUNCTION student_name(
        p_first_name IN VARCHAR2,
        p_last_name  IN VARCHAR2
    ) RETURN VARCHAR2 IS
    BEGIN
        RETURN TRIM(INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name)));
    END student_name;

    -- ========================================================================
    -- Function : seats_left (Overload 1 - by course_id)
    -- Purpose  : Returns available seats (max_students - Active enrollments).
    -- Params   : p_course_id IN NUMBER
    -- Rules    : R3 (counts only Active enrollments; NULL if course missing)
    -- ========================================================================
    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS
        v_max_students courses.max_students%TYPE;
        v_enrolled     NUMBER;
    BEGIN
        SELECT max_students
          INTO v_max_students
          FROM courses
         WHERE course_id = p_course_id;

        SELECT COUNT(*)
          INTO v_enrolled
          FROM enrollments
         WHERE course_id = p_course_id
           AND status = reg_constants_pkg.c_status_active;

        RETURN v_max_students - v_enrolled;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- ========================================================================
    -- Function : seats_left (Overload 2 - by course_code)
    -- Purpose  : Resolves course_id from course_code and delegates to Overload 1.
    -- Params   : p_course_code IN VARCHAR2
    -- Rules    : R3 (delegates to seats_left(p_course_id); NULL if not found)
    -- ========================================================================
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

    -- ========================================================================
    -- Function : format_rwf
    -- Purpose  : Formats a number as Rwandan Franc currency text.
    -- Params   : p_amount IN NUMBER
    -- Rules    : Produces format 'RWF 1,500,000'
    -- ========================================================================
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN reg_constants_pkg.c_currency_prefix || '0';
        END IF;

        RETURN reg_constants_pkg.c_currency_prefix
               || TRIM(TO_CHAR(ROUND(p_amount), '999,999,999,990'));
    END format_rwf;

END reg_util_pkg;
/

SHOW ERRORS PACKAGE reg_util_pkg;
SHOW ERRORS PACKAGE BODY reg_util_pkg;

-- ----------------------------------------------------------------------------
-- Verification Query: Prove all 7 functions work inside a single SELECT
-- ----------------------------------------------------------------------------
PROMPT === VERIFYING ALL REG_UTIL_PKG FUNCTIONS IN SQL SELECT ===

SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id)                      AS name_by_id,
       reg_util_pkg.student_name(s.first_name, s.last_name)         AS name_by_parts,
       c.course_code,
       reg_util_pkg.seats_left(c.course_id)                         AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code)                       AS seats_by_code,
       e.score                                                      AS raw_score,
       reg_util_pkg.round_score(e.score)                            AS rounded_score,
       reg_util_pkg.letter_grade(reg_util_pkg.round_score(e.score)) AS letter_grade,
       reg_util_pkg.format_rwf(1500000)                             AS sample_rwf
  FROM enrollments e
  JOIN students s ON e.student_id = s.student_id
  JOIN courses  c ON e.course_id  = c.course_id
 WHERE ROWNUM <= 10;

