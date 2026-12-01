-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared read-only helper functions (R5, R6, names,
--           seats, money format); safe to call inside SELECT
-- Public  : letter_grade, round_score,
--           student_name (2 versions), seats_left (2 versions),
--           format_rwf
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================
--
-- How Oracle chooses an overloaded version:
--   Oracle looks at the number, the order and the data type family of
--   the actual parameters in the call. student_name(1001) has one
--   NUMBER, so it runs version 1; student_name('ana', 'keza') has two
--   VARCHAR2 values, so it runs version 2. seats_left(103) gets a
--   NUMBER and runs version 1; seats_left('CS202') gets a VARCHAR2
--   and runs version 2.
--   Two versions that both take one NUMBER parameter would not work:
--   the call would look the same for both, so Oracle could not choose.
--   The package might compile, but every call gives PLS-00307
--   (too many declarations match this call). Changing only the
--   parameter name or only the return type is not enough.
-- ===========================================

SET SERVEROUTPUT ON SIZE UNLIMITED

CREATE OR REPLACE PACKAGE reg_util_pkg IS

    FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2;

    FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER;

    FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2;

    FUNCTION student_name (p_first_name IN VARCHAR2,
                           p_last_name  IN VARCHAR2) RETURN VARCHAR2;

    FUNCTION seats_left (p_course_id IN NUMBER) RETURN NUMBER;

    FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER;

    FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2;

END reg_util_pkg;
/
SHOW ERRORS PACKAGE reg_util_pkg

CREATE OR REPLACE PACKAGE BODY reg_util_pkg IS

    -- -------------------------------------------
    -- letter_grade
    -- Purpose : turn a score into a letter grade
    -- Params  : p_score IN - the score (may be NULL)
    -- Rules   : R6 ; returns NULL for a NULL score
    -- -------------------------------------------
    FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN CASE
                   WHEN p_score >= reg_constants_pkg.c_grade_a_min THEN reg_constants_pkg.c_letter_a
                   WHEN p_score >= reg_constants_pkg.c_grade_b_min THEN reg_constants_pkg.c_letter_b
                   WHEN p_score >= reg_constants_pkg.c_grade_c_min THEN reg_constants_pkg.c_letter_c
                   WHEN p_score >= reg_constants_pkg.c_grade_d_min THEN reg_constants_pkg.c_letter_d
                   ELSE reg_constants_pkg.c_letter_f
               END;
    END letter_grade;

    -- -------------------------------------------
    -- round_score
    -- Purpose : round a score to the nearest step (0.5)
    -- Params  : p_score IN - the raw score
    -- Rules   : R5 (rounding part)
    -- -------------------------------------------
    FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN ROUND(p_score / reg_constants_pkg.c_score_step)
               * reg_constants_pkg.c_score_step;
    END round_score;

    -- -------------------------------------------
    -- student_name (version 2)
    -- Purpose : build "First Last" from two parts, trimmed, proper case
    -- Params  : p_first_name IN, p_last_name IN
    -- Rules   : none (formatting helper)
    -- -------------------------------------------
    FUNCTION student_name (p_first_name IN VARCHAR2,
                           p_last_name  IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN TRIM(INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name)));
    END student_name;

    -- -------------------------------------------
    -- student_name (version 1)
    -- Purpose : full name of a student found by ID
    -- Params  : p_student_id IN
    -- Rules   : returns 'Unknown student' when the ID does not exist
    -- -------------------------------------------
    FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2 IS
        v_first students.first_name%TYPE;
        v_last  students.last_name%TYPE;
    BEGIN
        SELECT first_name, last_name
        INTO   v_first, v_last
        FROM   students
        WHERE  student_id = p_student_id;

        RETURN student_name(p_first_name => v_first, p_last_name => v_last);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN reg_constants_pkg.c_unknown_student;
    END student_name;

    -- -------------------------------------------
    -- seats_left (version 1)
    -- Purpose : free seats in a course found by ID
    -- Params  : p_course_id IN
    -- Rules   : R3 ; max_students minus Active enrollments,
    --           NULL if the course does not exist
    -- -------------------------------------------
    FUNCTION seats_left (p_course_id IN NUMBER) RETURN NUMBER IS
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
        AND    status    = reg_constants_pkg.c_enrollment_active;

        RETURN v_max - v_active;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- -------------------------------------------
    -- seats_left (version 2)
    -- Purpose : free seats in a course found by course code
    -- Params  : p_course_code IN (e.g. 'CS202')
    -- Rules   : R3 ; finds the ID, then calls version 1
    -- -------------------------------------------
    FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id
        INTO   v_course_id
        FROM   courses
        WHERE  UPPER(course_code) = UPPER(TRIM(p_course_code));

        RETURN seats_left(p_course_id => v_course_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- -------------------------------------------
    -- format_rwf
    -- Purpose : show an amount as text, e.g. 'RWF 1,500,000'
    -- Params  : p_amount IN
    -- Rules   : R10 (display of tuition) ; NULL stays NULL
    -- -------------------------------------------
    FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN NULL;
        END IF;

        RETURN reg_constants_pkg.c_currency || ' '
               || TO_CHAR(p_amount, 'FM999,999,999,999,990');
    END format_rwf;

END reg_util_pkg;
/
SHOW ERRORS PACKAGE BODY reg_util_pkg

SET LINESIZE 250
SET PAGESIZE 100
COLUMN grade          FORMAT A5
COLUMN name_by_id     FORMAT A20
COLUMN name_by_parts  FORMAT A20
COLUMN course_fee     FORMAT A15
COLUMN unknown_name   FORMAT A18
COLUMN null_grade     FORMAT A10
COLUMN proper_case    FORMAT A15

PROMPT ===== Proof: every reg_util_pkg function used inside one SELECT =====

SELECT e.enrollment_id,
       e.score,
       reg_util_pkg.round_score(e.score)                          AS rounded,
       reg_util_pkg.letter_grade(e.score)                         AS grade,
       reg_util_pkg.student_name(e.student_id)                    AS name_by_id,
       reg_util_pkg.student_name(s.first_name, s.last_name)       AS name_by_parts,
       reg_util_pkg.seats_left(c.course_id)                       AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code)                     AS seats_by_code,
       reg_util_pkg.format_rwf(c.credits * 150000)                AS course_fee
FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
JOIN   courses  c ON c.course_id  = e.course_id
WHERE  e.enrollment_id <= 10
ORDER BY e.enrollment_id;

PROMPT ===== Edge cases: unknown student, missing course, NULL score, proper case =====

SELECT reg_util_pkg.student_name(999999)              AS unknown_name,
       reg_util_pkg.seats_left(999999)                AS no_course_by_id,
       reg_util_pkg.seats_left('XX999')               AS no_course_by_code,
       reg_util_pkg.letter_grade(NULL)                AS null_grade,
       reg_util_pkg.student_name('  aLiCe ', 'UWASE') AS proper_case
FROM   dual;