-- PACKAGE : reg_util_pkg
-- Purpose : shared helper functions of the Registrar Module.
--           All functions are IN-only, never change data and can be
--           called from a SELECT statement.
-- Public  : letter_grade, round_score,
--           student_name (2 versions), seats_left (2 versions),
--           format_rwf
-- Depends : reg_constants_pkg
-- Author  : Samuella | ID: 28288
SET SERVEROUTPUT ON;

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

-- OVERLOADING
-- Oracle chooses the version at COMPILE time by looking at the NAME of the
-- function plus the NUMBER, ORDER and DATATYPE of the arguments in the call:
--   student_name(1001)              -> one NUMBER      -> version 1
--   student_name('jOHN', 'sMITH')   -> two VARCHAR2    -> version 2
--   seats_left(103)                 -> one NUMBER      -> version 1
--   seats_left('CS202')             -> one VARCHAR2    -> version 2
-- Two versions that both take one NUMBER would have the SAME signature
-- (parameter names and return types are not used to tell them apart), so
-- Oracle could not decide which one a call such as f(103) means and the
-- call would be rejected as ambiguous (PLS-00307).
CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    -- letter_grade
    -- Purpose : convert a score to a letter grade
    -- Params  : p_score - the score (may be NULL)
    -- Rules   : R6 (boundaries come from reg_constants_pkg)
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE
                   WHEN p_score IS NULL                              THEN NULL
                   WHEN p_score >= reg_constants_pkg.c_grade_a_min   THEN 'A'
                   WHEN p_score >= reg_constants_pkg.c_grade_b_min   THEN 'B'
                   WHEN p_score >= reg_constants_pkg.c_grade_c_min   THEN 'C'
                   WHEN p_score >= reg_constants_pkg.c_grade_d_min   THEN 'D'
                   ELSE 'F'
               END;
    END letter_grade;

    -- round_score
    -- Purpose : round a score to the nearest step (0.5)
    -- Params  : p_score - the score (NULL gives NULL)
    -- Rules   : R5 (step comes from reg_constants_pkg)
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN ROUND(p_score / reg_constants_pkg.c_score_step)
               * reg_constants_pkg.c_score_step;
    END round_score;

    -- student_name (version 1)
    -- Purpose : full name of a student by ID
    -- Params  : p_student_id - the student ID
    -- Returns : 'First Last', or 'Unknown student' if not found
    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS
        v_name VARCHAR2(101);
    BEGIN
        SELECT first_name || ' ' || last_name
        INTO   v_name
        FROM   students
        WHERE  student_id = p_student_id;

        RETURN v_name;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;

    -- student_name (version 2)
    -- Purpose : build a clean name from two text parts
    -- Params  : p_first_name, p_last_name - raw name parts
    -- Returns : trimmed name in proper case, e.g. 'John Manager'
    FUNCTION student_name(p_first_name IN VARCHAR2,
                          p_last_name  IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name));
    END student_name;

    -- seats_left (version 1)
    -- Purpose : max_students minus the Active enrollments
    -- Params  : p_course_id - the course ID
    -- Returns : free seats, or NULL if the course does not exist
    -- Rules   : R3 (Active status comes from reg_constants_pkg)
    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS
        v_max   courses.max_students%TYPE;
        v_taken NUMBER;
    BEGIN
        SELECT max_students
        INTO   v_max
        FROM   courses
        WHERE  course_id = p_course_id;

        SELECT COUNT(*)
        INTO   v_taken
        FROM   enrollments
        WHERE  course_id = p_course_id
        AND    status    = reg_constants_pkg.c_enrollment_active;

        RETURN v_max - v_taken;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- seats_left (version 2)
    -- Purpose : free seats found by course code
    -- Params  : p_course_code - e.g. 'CS202'
    -- Returns : free seats, or NULL if the code does not exist
    -- Note    : finds the ID, then CALLS version 1 (no repeated logic)
    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id
        INTO   v_course_id
        FROM   courses
        WHERE  course_code = UPPER(TRIM(p_course_code));

        RETURN seats_left(v_course_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- format_rwf
    -- Purpose : show an amount as text with thousands separators
    -- Params  : p_amount - amount in RWF (NULL gives NULL)
    -- Returns : e.g. 'RWF 1,500,000'
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN 'RWF ' || TO_CHAR(p_amount, 'FM999,999,999,990');
    END format_rwf;

END reg_util_pkg;
/

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REG_UTIL_PKG'
ORDER BY object_type;

SELECT e.enrollment_id,
       reg_util_pkg.student_name(e.student_id)                 AS name_by_id,
       reg_util_pkg.student_name(s.first_name, s.last_name)    AS name_by_parts,
       c.course_code,
       e.score,
       reg_util_pkg.round_score(e.score)                       AS rounded_score,
       reg_util_pkg.letter_grade(e.score)                      AS letter,
       reg_util_pkg.seats_left(e.course_id)                    AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code)                  AS seats_by_code,
       reg_util_pkg.format_rwf(c.credits * 150000)             AS course_tuition
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
JOIN courses  c ON c.course_id  = e.course_id
ORDER BY e.enrollment_id
FETCH FIRST 10 ROWS ONLY;

SELECT reg_util_pkg.student_name(9999)                  AS unknown_student,
       reg_util_pkg.seats_left(999)                     AS unknown_course_id,
       reg_util_pkg.seats_left('XX999')                 AS unknown_course_code,
       reg_util_pkg.student_name('  jOHN ', ' mANAGER ') AS proper_case_name,
       reg_util_pkg.round_score(87.3)                   AS rounded_87_3,
       reg_util_pkg.letter_grade(89.99)                 AS grade_89_99,
       reg_util_pkg.letter_grade(90)                    AS grade_90,
       reg_util_pkg.format_rwf(1500000)                 AS formatted
FROM dual;
