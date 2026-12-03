-- ============================================================================
-- SCRIPT  : 03_reg_util_pkg.sql
-- PURPOSE : Phase 2 - Shared Utility Functions and Overloading (reg_util_pkg)
-- AUTHOR  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ============================================================================

SET DEFINE OFF;
SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 200;
SET PAGESIZE 100;

-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared read-only helper functions and overloaded utilities (R3, R5, R6, R10)
-- Public  : letter_grade, round_score, student_name (2 versions),
--           seats_left (2 versions), format_rwf
-- Author  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
CREATE OR REPLACE PACKAGE reg_util_pkg AS

    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2;

    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER;

    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2;

    FUNCTION student_name(p_first_name IN VARCHAR2,
                          p_last_name  IN VARCHAR2) RETURN VARCHAR2;

    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER;

    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER;

    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2;

END reg_util_pkg;
/

SHOW ERRORS PACKAGE reg_util_pkg;

/*
 * Overloading Resolution Note:
 * Oracle resolves overloaded routines within a package by inspecting the number,
 * order, and datatype families of the formal parameters in the call:
 *   - student_name: version 1 accepts 1 NUMBER parameter (p_student_id), whereas
 *     version 2 accepts 2 VARCHAR2 parameters (p_first_name, p_last_name).
 *     The difference in both parameter count and datatype lets Oracle select the
 *     exact match at compile time.
 *   - seats_left: version 1 accepts a single NUMBER (p_course_id) and version 2
 *     accepts a single VARCHAR2 (p_course_code). Because NUMBER and VARCHAR2 belong
 *     to distinct datatype families, Oracle picks version 1 for numeric arguments
 *     and version 2 for character literals or VARCHAR2 variables.
 *   - Why two versions both taking a single NUMBER parameter would NOT work:
 *     Oracle does NOT consider parameter names (unless named notation is forced)
 *     or return types when disambiguating overloads. Two functions with identical
 *     parameter counts and datatypes (e.g., f(p_a NUMBER) and f(p_b NUMBER)) have
 *     the same signature, causing compilation/call ambiguity (PLS-00307: too many
 *     declarations match this call).
 */

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    -- ===========================================
    -- FUNCTION: letter_grade
    -- Purpose : converts numeric score to letter grade using reg_constants_pkg
    -- Params  : p_score IN NUMBER
    -- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
    -- Rules   : R6
    -- ===========================================
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        CASE
            WHEN p_score IS NULL THEN
                RETURN NULL;
            WHEN p_score >= reg_constants_pkg.c_grade_a_min THEN
                RETURN reg_constants_pkg.c_grade_a;
            WHEN p_score >= reg_constants_pkg.c_grade_b_min THEN
                RETURN reg_constants_pkg.c_grade_b;
            WHEN p_score >= reg_constants_pkg.c_grade_c_min THEN
                RETURN reg_constants_pkg.c_grade_c;
            WHEN p_score >= reg_constants_pkg.c_grade_d_min THEN
                RETURN reg_constants_pkg.c_grade_d;
            ELSE
                RETURN reg_constants_pkg.c_grade_f;
        END CASE;
    END letter_grade;

    -- ===========================================
    -- FUNCTION: round_score
    -- Purpose : rounds score to nearest step defined in reg_constants_pkg (0.5)
    -- Params  : p_score IN NUMBER
    -- Returns : NUMBER (rounded score, or NULL when p_score is NULL)
    -- Rules   : R5
    -- ===========================================
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN ROUND(p_score / reg_constants_pkg.c_score_step) * reg_constants_pkg.c_score_step;
    END round_score;

    -- ===========================================
    -- FUNCTION: student_name (version 1)
    -- Purpose : returns formatted full name for a student ID, or 'Unknown student'
    -- Params  : p_student_id IN NUMBER
    -- Returns : VARCHAR2
    -- Rules   : Uses student_name (version 2) for consistent formatting
    -- ===========================================
    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS
        v_first students.first_name%TYPE;
        v_last  students.last_name%TYPE;
    BEGIN
        SELECT first_name, last_name
        INTO   v_first, v_last
        FROM   students
        WHERE  student_id = p_student_id;

        RETURN student_name(v_first, v_last);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;

    -- ===========================================
    -- FUNCTION: student_name (version 2)
    -- Purpose : builds a trimmed, proper-case full name from first and last name
    -- Params  : p_first_name IN VARCHAR2, p_last_name IN VARCHAR2
    -- Returns : VARCHAR2
    -- Rules   : Helper formatting
    -- ===========================================
    FUNCTION student_name(p_first_name IN VARCHAR2,
                          p_last_name  IN VARCHAR2) RETURN VARCHAR2 IS
        v_full VARCHAR2(120);
    BEGIN
        v_full := TRIM(NVL(TRIM(p_first_name), '') || ' ' || NVL(TRIM(p_last_name), ''));
        IF v_full IS NULL THEN
            RETURN 'Unknown student';
        END IF;

        RETURN INITCAP(v_full);
    END student_name;

    -- ===========================================
    -- FUNCTION: seats_left (version 1)
    -- Purpose : returns available seats for a course ID (max_students - Active)
    -- Params  : p_course_id IN NUMBER
    -- Returns : NUMBER (NULL if course does not exist)
    -- Rules   : R3
    -- ===========================================
    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS
        v_max    courses.max_students%TYPE;
        v_active NUMBER;
    BEGIN
        SELECT max_students
        INTO   v_max
        FROM   courses
        WHERE  course_id = p_course_id;

        SELECT COUNT(*)
        INTO   v_active
        FROM   enrollments
        WHERE  course_id = p_course_id
        AND    status = reg_constants_pkg.c_enrollment_active;

        RETURN v_max - v_active;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- ===========================================
    -- FUNCTION: seats_left (version 2)
    -- Purpose : finds course_id by course_code and delegates to version 1
    -- Params  : p_course_code IN VARCHAR2
    -- Returns : NUMBER (NULL if course code does not exist)
    -- Rules   : R3
    -- ===========================================
    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id
        INTO   v_course_id
        FROM   courses
        WHERE  UPPER(TRIM(course_code)) = UPPER(TRIM(p_course_code));

        RETURN seats_left(v_course_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- ===========================================
    -- FUNCTION: format_rwf
    -- Purpose : formats a monetary amount with currency prefix and grouping
    -- Params  : p_amount IN NUMBER
    -- Returns : VARCHAR2 (e.g. 'RWF 1,500,000')
    -- Rules   : R10
    -- ===========================================
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        RETURN reg_constants_pkg.c_currency_code || ' ' ||
               TO_CHAR(NVL(p_amount, 0), 'FM999,999,999,990');
    END format_rwf;

END reg_util_pkg;
/

SHOW ERRORS PACKAGE BODY reg_util_pkg;

-- Verification: Call every public function (including all overloads) in one SELECT on real rows
COLUMN name_by_id       FORMAT A18
COLUMN name_by_parts    FORMAT A18
COLUMN computed_grade   FORMAT A6
COLUMN formatted_amount FORMAT A15

SELECT e.enrollment_id,
       reg_util_pkg.student_name(s.student_id)                   AS name_by_id,
       reg_util_pkg.student_name(s.first_name, s.last_name)      AS name_by_parts,
       c.course_code,
       e.score                                                   AS raw_score,
       reg_util_pkg.round_score(e.score)                         AS rounded_score,
       reg_util_pkg.letter_grade(e.score)                        AS computed_grade,
       reg_util_pkg.seats_left(c.course_id)                      AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code)                    AS seats_by_code,
       reg_util_pkg.format_rwf(NVL(e.score, 0) * 10000)          AS formatted_amount
FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
JOIN   courses  c ON c.course_id  = e.course_id
WHERE  e.enrollment_id <= 10
ORDER BY e.enrollment_id;
