-- =====================================================================
-- FILE   : 03_reg_util_pkg.sql
-- PHASE  : 2 - reg_util_pkg (15 pts)
-- AUTHOR : Hornella Murerwa | ID: 28229
-- COURSE : INSY 8311 - Database Development with PL/SQL
-- =====================================================================
-- Shared, SQL-callable, side-effect-free helper functions used by
-- registrar_pkg and report_pkg.  Demonstrates overloading of
-- student_name and seats_left.
-- =====================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED

-- ----------------------------------------------------------------
-- SPECIFICATION
-- ----------------------------------------------------------------
CREATE OR REPLACE PACKAGE reg_util_pkg AS
    -- ==========================================================
    -- PACKAGE : reg_util_pkg
    -- Purpose : Shared pure functions (deterministic, no DML),
    --           usable from both SQL and PL/SQL.
    -- Public  : letter_grade, round_score,
    --           student_name (2 versions - overloaded),
    --           seats_left   (2 versions - overloaded),
    --           format_rwf
    -- Author  : Hornella Murerwa | ID: 28229
    -- ==========================================================

    FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2;

    FUNCTION round_score  (p_score IN NUMBER) RETURN NUMBER;

    -- Overloaded student_name
    FUNCTION student_name (p_student_id IN NUMBER)   RETURN VARCHAR2;
    FUNCTION student_name (p_first_name IN VARCHAR2,
                           p_last_name  IN VARCHAR2) RETURN VARCHAR2;

    -- Overloaded seats_left
    FUNCTION seats_left   (p_course_id   IN NUMBER)   RETURN NUMBER;
    FUNCTION seats_left   (p_course_code IN VARCHAR2) RETURN NUMBER;

    FUNCTION format_rwf   (p_amount IN NUMBER) RETURN VARCHAR2;

END reg_util_pkg;
/
SHOW ERRORS

-- ----------------------------------------------------------------
-- BODY
-- ----------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    ------------------------------------------------------------
    -- letter_grade (R6)
    -- Returns NULL for NULL input.  Uses CASE on the constants
    -- from reg_constants_pkg, never hard-coded numbers.
    ------------------------------------------------------------
    FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_score IS NULL THEN RETURN NULL; END IF;
        RETURN CASE
                 WHEN p_score >= reg_constants_pkg.c_grade_a_min THEN 'A'
                 WHEN p_score >= reg_constants_pkg.c_grade_b_min THEN 'B'
                 WHEN p_score >= reg_constants_pkg.c_grade_c_min THEN 'C'
                 WHEN p_score >= reg_constants_pkg.c_grade_d_min THEN 'D'
                 ELSE 'F'
               END;
    END letter_grade;

    ------------------------------------------------------------
    -- round_score (R5) - nearest 0.5
    ------------------------------------------------------------
    FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_score IS NULL THEN RETURN NULL; END IF;
        RETURN ROUND(p_score / reg_constants_pkg.c_round_step)
             * reg_constants_pkg.c_round_step;
    END round_score;

    ------------------------------------------------------------
    -- student_name (by id)
    ------------------------------------------------------------
    FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2 IS
        v_fn students.first_name%TYPE;
        v_ln students.last_name%TYPE;
    BEGIN
        SELECT first_name, last_name
        INTO   v_fn, v_ln
        FROM   students
        WHERE  student_id = p_student_id;
        RETURN student_name(v_fn, v_ln);   -- delegate to version 2
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN 'Unknown student';
    END student_name;

    ------------------------------------------------------------
    -- student_name (by parts) - trimmed + INITCAP
    ------------------------------------------------------------
    FUNCTION student_name (p_first_name IN VARCHAR2,
                           p_last_name  IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name));
    END student_name;

    ------------------------------------------------------------
    -- seats_left (by course id)
    ------------------------------------------------------------
    FUNCTION seats_left (p_course_id IN NUMBER) RETURN NUMBER IS
        v_max    courses.max_students%TYPE;
        v_active NUMBER;
    BEGIN
        SELECT max_students INTO v_max
        FROM   courses WHERE course_id = p_course_id;

        SELECT COUNT(*) INTO v_active
        FROM   enrollments
        WHERE  course_id = p_course_id
        AND    status    = reg_constants_pkg.c_enrol_active;

        RETURN v_max - v_active;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN NULL;
    END seats_left;

    ------------------------------------------------------------
    -- seats_left (by course code) - delegates to id version
    ------------------------------------------------------------
    FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id INTO v_id
        FROM   courses WHERE course_code = p_course_code;
        RETURN seats_left(v_id);   -- call version 1
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN NULL;
    END seats_left;

    ------------------------------------------------------------
    -- format_rwf - e.g. 1500000 -> 'RWF 1,500,000'
    ------------------------------------------------------------
    FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN RETURN 'RWF 0'; END IF;
        RETURN 'RWF ' || TRIM(TO_CHAR(p_amount,'FM999,999,999,999'));
    END format_rwf;

END reg_util_pkg;
/
SHOW ERRORS

-- =====================================================================
-- COMMENT: Overloading in Oracle
--   Oracle resolves which student_name / seats_left to call by looking
--   at the NUMBER vs VARCHAR2 data type of the single IN argument.
--   This is why two versions that both accepted a single NUMBER could
--   never compile together: the compiler could not tell them apart,
--   and PLS-00307 would be raised (too many declarations match).
-- =====================================================================

PROMPT ==========================================================
PROMPT  Proof that every reg_util_pkg function is callable from SQL
PROMPT ==========================================================

COLUMN sid          FORMAT 9999
COLUMN name_by_id   FORMAT A28
COLUMN name_by_parts FORMAT A28
COLUMN raw_score    FORMAT 999.99
COLUMN rounded      FORMAT 999.99
COLUMN grade        FORMAT A5
COLUMN seats_id     FORMAT 999
COLUMN seats_code   FORMAT 999
COLUMN tuition_txt  FORMAT A20

SELECT s.student_id AS sid,
       reg_util_pkg.student_name(s.student_id)                  AS name_by_id,
       reg_util_pkg.student_name(s.first_name, s.last_name)     AS name_by_parts,
       87.3                                                     AS raw_score,
       reg_util_pkg.round_score(87.3)                           AS rounded,
       reg_util_pkg.letter_grade(87.3)                          AS grade,
       reg_util_pkg.seats_left(103)                             AS seats_id,
       reg_util_pkg.seats_left('CS202')                         AS seats_code,
       reg_util_pkg.format_rwf(1500000)                         AS tuition_txt
FROM   students s
WHERE  s.student_id = 1001;
