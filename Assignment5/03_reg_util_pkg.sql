-- ============================================================================
-- PACKAGE   : reg_util_pkg
-- PHASE     : Phase 2 - Utility Package with Overloading (Spec and Body)
-- COURSE    : INSY 8311 - Database Development with PL/SQL
-- AUTHOR    : Ineza Daniella | ID: 26897
-- TARGET    : Oracle Database 21c XE (PDB: XEPDB1 / Schema: LECTURER)
-- PURPOSE   : General-purpose pure helper routines for grade assignment,
--             score rounding, name formatting, course seat calculation,
--             and currency formatting. Usable directly in SQL statements.
-- ============================================================================
-- OVERLOADING EXPLANATION:
-- How Oracle distinguishes overloaded versions:
-- 1. For student_name:
--    - Version 1 accepts one parameter (p_student_id NUMBER).
--    - Version 2 accepts two parameters (p_first_name VARCHAR2, p_last_name VARCHAR2).
--    Oracle matches the signature based on the parameter count (arity) and datatypes.
-- 2. For seats_left:
--    - Version 1 accepts p_course_id NUMBER.
--    - Version 2 accepts p_course_code VARCHAR2.
--    Oracle matches the signature based on the formal parameter's datatype family.
--
-- Why two versions that both take a single NUMBER parameter would NOT work:
-- If two subprograms have the same name, the same number of parameters, and the
-- same parameter datatypes (e.g. seats_left(p_course_id NUMBER) and
-- seats_left(p_dept_id NUMBER)), the PL/SQL compiler cannot distinguish which
-- implementation to bind at invocation time. Parameter names alone cannot resolve
-- overloading. Oracle raises compilation error:
-- "PLS-00305: previous subprogram with duplicate signature".
-- ============================================================================

SET DEFINE OFF;
SET SERVEROUTPUT ON SIZE UNLIMITED;

-- ============================================================================
-- PACKAGE SPECIFICATION
-- ============================================================================
CREATE OR REPLACE PACKAGE reg_util_pkg AS

    -- Function 1: Letter grade determination from raw score (Rule R6)
    FUNCTION letter_grade(p_score NUMBER) RETURN VARCHAR2;

    -- Function 2: Score rounding to nearest 0.5 (Rule R5)
    FUNCTION round_score(p_score NUMBER) RETURN NUMBER;

    -- Function 3: Student full name by ID (Version 1 - 1 parameter)
    FUNCTION student_name(p_student_id NUMBER) RETURN VARCHAR2;

    -- Function 4: Student full name by first/last parts (Version 2 - 2 parameters)
    FUNCTION student_name(p_first_name VARCHAR2, p_last_name VARCHAR2) RETURN VARCHAR2;

    -- Function 5: Available course seats by Course ID (Version 1 - NUMBER)
    FUNCTION seats_left(p_course_id NUMBER) RETURN NUMBER;

    -- Function 6: Available course seats by Course Code (Version 2 - VARCHAR2)
    -- Must invoke version 1 internally
    FUNCTION seats_left(p_course_code VARCHAR2) RETURN NUMBER;

    -- Function 7: Currency formatting to Rwandan Francs (RWF)
    FUNCTION format_rwf(p_amount NUMBER) RETURN VARCHAR2;

END reg_util_pkg;
/

-- Verify spec compilation
SHOW ERRORS PACKAGE reg_util_pkg;


-- ============================================================================
-- PACKAGE BODY
-- ============================================================================
CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    -- ------------------------------------------------------------------------
    -- Function: letter_grade
    -- Purpose : Map numerical score to letter grade (A, B, C, D, F) per Rule R6.
    --           Returns NULL for a NULL score.
    -- ------------------------------------------------------------------------
    FUNCTION letter_grade(p_score NUMBER) RETURN VARCHAR2 IS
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

    -- ------------------------------------------------------------------------
    -- Function: round_score
    -- Purpose : Round raw score to nearest 0.5 step per Rule R5.
    -- ------------------------------------------------------------------------
    FUNCTION round_score(p_score NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN ROUND(p_score / reg_constants_pkg.c_round_step) * reg_constants_pkg.c_round_step;
    END round_score;

    -- ------------------------------------------------------------------------
    -- Function: student_name (Version 2 - first and last name strings)
    -- Purpose : Concatenates trimmed and title-cased names.
    -- ------------------------------------------------------------------------
    FUNCTION student_name(p_first_name VARCHAR2, p_last_name VARCHAR2) RETURN VARCHAR2 IS
        v_first VARCHAR2(100);
        v_last  VARCHAR2(100);
    BEGIN
        v_first := TRIM(p_first_name);
        v_last  := TRIM(p_last_name);
        IF v_first IS NULL AND v_last IS NULL THEN
            RETURN 'Unknown student';
        ELSIF v_first IS NULL THEN
            RETURN INITCAP(v_last);
        ELSIF v_last IS NULL THEN
            RETURN INITCAP(v_first);
        ELSE
            RETURN INITCAP(v_first) || ' ' || INITCAP(v_last);
        END IF;
    END student_name;

    -- ------------------------------------------------------------------------
    -- Function: student_name (Version 1 - student ID)
    -- Purpose : Retrieves student's first and last name from STUDENTS table
    --           and delegates formatting to Version 2.
    -- ------------------------------------------------------------------------
    FUNCTION student_name(p_student_id NUMBER) RETURN VARCHAR2 IS
        v_first students.first_name%TYPE;
        v_last  students.last_name%TYPE;
    BEGIN
        IF p_student_id IS NULL THEN
            RETURN 'Unknown student';
        END IF;

        SELECT first_name, last_name
        INTO v_first, v_last
        FROM students
        WHERE student_id = p_student_id;

        RETURN student_name(v_first, v_last);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;

    -- ------------------------------------------------------------------------
    -- Function: seats_left (Version 1 - course ID)
    -- Purpose : Returns max_students minus count of Active enrollments.
    --           Returns NULL if course does not exist.
    -- ------------------------------------------------------------------------
    FUNCTION seats_left(p_course_id NUMBER) RETURN NUMBER IS
        v_max_students   courses.max_students%TYPE;
        v_active_enrolled NUMBER;
    BEGIN
        IF p_course_id IS NULL THEN
            RETURN NULL;
        END IF;

        SELECT max_students
        INTO v_max_students
        FROM courses
        WHERE course_id = p_course_id;

        SELECT COUNT(*)
        INTO v_active_enrolled
        FROM enrollments
        WHERE course_id = p_course_id
          AND status = reg_constants_pkg.c_status_active;

        RETURN (v_max_students - v_active_enrolled);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- ------------------------------------------------------------------------
    -- Function: seats_left (Version 2 - course code)
    -- Purpose : Resolves course_code to course_id, then invokes Version 1.
    -- ------------------------------------------------------------------------
    FUNCTION seats_left(p_course_code VARCHAR2) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        IF p_course_code IS NULL THEN
            RETURN NULL;
        END IF;

        SELECT course_id
        INTO v_course_id
        FROM courses
        WHERE UPPER(TRIM(course_code)) = UPPER(TRIM(p_course_code));

        -- Delegate to Version 1 (NUMBER)
        RETURN seats_left(v_course_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- ------------------------------------------------------------------------
    -- Function: format_rwf
    -- Purpose : Formats numerical amount to currency string (e.g. 'RWF 1,500,000')
    -- ------------------------------------------------------------------------
    FUNCTION format_rwf(p_amount NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN 'RWF 0';
        END IF;
        RETURN 'RWF ' || TO_CHAR(p_amount, 'FM999,999,990');
    END format_rwf;

END reg_util_pkg;
/

-- Verify body compilation
SHOW ERRORS PACKAGE BODY reg_util_pkg;


-- ============================================================================
-- PROOF QUERY: Demonstrating that all reg_util_pkg functions are pure and
-- callable inside a standard SQL SELECT statement on real rows.
-- ============================================================================
PROMPT 
PROMPT --- PROOF: Calling All reg_util_pkg Functions in a Single SQL SELECT Query ---
COLUMN raw_score FORMAT 990.00 HEADING "Raw Score"
COLUMN rounded_score FORMAT 990.0 HEADING "Rounded"
COLUMN letter_grd FORMAT A6 HEADING "Grade"
COLUMN name_v1 FORMAT A20 HEADING "Name (ID v1)"
COLUMN name_v2 FORMAT A20 HEADING "Name (Parts v2)"
COLUMN seats_v1 FORMAT 9999 HEADING "Seats (ID)"
COLUMN seats_v2 FORMAT 9999 HEADING "Seats (Code)"
COLUMN formatted_tuition FORMAT A16 HEADING "Formatted RWF"

SELECT 
    e.score                                             AS raw_score,
    reg_util_pkg.round_score(e.score)                  AS rounded_score,
    reg_util_pkg.letter_grade(e.score)                 AS letter_grd,
    reg_util_pkg.student_name(s.student_id)            AS name_v1,
    reg_util_pkg.student_name(s.first_name, s.last_name) AS name_v2,
    reg_util_pkg.seats_left(c.course_id)               AS seats_v1,
    reg_util_pkg.seats_left(c.course_code)             AS seats_v2,
    reg_util_pkg.format_rwf(c.credits * 150000)        AS formatted_tuition
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id
WHERE e.enrollment_id BETWEEN 1 AND 5
ORDER BY e.enrollment_id;

PROMPT 
PROMPT [03_reg_util_pkg.sql executed successfully]
