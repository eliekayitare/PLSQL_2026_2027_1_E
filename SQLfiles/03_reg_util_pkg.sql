
SET SERVEROUTPUT ON



CREATE OR REPLACE PACKAGE reg_util_pkg IS

    FUNCTION letter_grade(p_score NUMBER) RETURN VARCHAR2;

    FUNCTION round_score(p_score NUMBER) RETURN NUMBER;

    FUNCTION student_name(p_student_id NUMBER) RETURN VARCHAR2;

    
    FUNCTION student_name(p_first_name VARCHAR2,
                          p_last_name  VARCHAR2) RETURN VARCHAR2;

    
    FUNCTION seats_left(p_course_id NUMBER) RETURN NUMBER;

    
    FUNCTION seats_left(p_course_code VARCHAR2) RETURN NUMBER;

    FUNCTION format_rwf(p_amount NUMBER) RETURN VARCHAR2;

END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg IS

    -- -------------------------------------------
    -- FUNCTION: letter_grade
    -- Purpose : turns a score into a letter grade
    -- Params  : p_score IN NUMBER
    -- Returns : 'A'..'F', or NULL when the score is NULL
    -- Rules   : R6
    -- -------------------------------------------
    FUNCTION letter_grade(p_score NUMBER) RETURN VARCHAR2 IS
    BEGIN
        -- no score yet means no grade yet
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;

        -- check from the highest band down; the first match wins
        RETURN CASE
                 WHEN p_score >= reg_constants_pkg.c_grade_a THEN 'A'
                 WHEN p_score >= reg_constants_pkg.c_grade_b THEN 'B'
                 WHEN p_score >= reg_constants_pkg.c_grade_c THEN 'C'
                 WHEN p_score >= reg_constants_pkg.c_grade_d THEN 'D'
                 ELSE 'F'
               END;
    END letter_grade;

    -- -------------------------------------------
    -- FUNCTION: round_score
    -- Purpose : rounds a score to the nearest 0.5
    -- Params  : p_score IN NUMBER
    -- Returns : rounded score (NULL stays NULL)
    -- Rules   : R5
    -- -------------------------------------------
    FUNCTION round_score(p_score NUMBER) RETURN NUMBER IS
    BEGIN
        -- 87.3 / 0.5 = 174.6 -> ROUND = 175 -> 175 * 0.5 = 87.5
        RETURN ROUND(p_score / reg_constants_pkg.c_score_step)
               * reg_constants_pkg.c_score_step;
    END round_score;

    -- -------------------------------------------
    -- FUNCTION: student_name (version 2)
    -- Purpose : builds "First Last", trimmed and in proper case
    -- Params  : p_first_name IN VARCHAR2, p_last_name IN VARCHAR2
    -- Returns : the full name
    -- Rules   : none (helper)
    -- Written before version 1 because version 1 calls it.
    -- -------------------------------------------
    FUNCTION student_name(p_first_name VARCHAR2,
                          p_last_name  VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        -- TRIM removes spaces, INITCAP makes 'aLiCe' -> 'Alice'
        RETURN INITCAP(TRIM(p_first_name)) || ' '
            || INITCAP(TRIM(p_last_name));
    END student_name;

    -- -------------------------------------------
    -- FUNCTION: student_name (version 1)
    -- Purpose : finds a student's full name by ID
    -- Params  : p_student_id IN NUMBER
    -- Returns : full name, or 'Unknown student'
    -- Rules   : none (helper)
    -- -------------------------------------------
    FUNCTION student_name(p_student_id NUMBER) RETURN VARCHAR2 IS
        v_first students.first_name%TYPE;
        v_last  students.last_name%TYPE;
    BEGIN
        SELECT first_name, last_name
        INTO   v_first, v_last
        FROM   students
        WHERE  student_id = p_student_id;

        -- reuse version 2 to build the name (no repeated logic)
        RETURN student_name(v_first, v_last);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;

    -- -------------------------------------------
    -- FUNCTION: seats_left (version 1)
    -- Purpose : free seats in a course
    -- Params  : p_course_id IN NUMBER
    -- Returns : max_students - Active enrollments,
    --           NULL if the course does not exist
    -- Rules   : R3
    -- -------------------------------------------
    FUNCTION seats_left(p_course_id NUMBER) RETURN NUMBER IS
        v_max   courses.max_students%TYPE;
        v_taken NUMBER;
    BEGIN
        -- step 1: capacity of the course (fails if no such course)
        SELECT max_students
        INTO   v_max
        FROM   courses
        WHERE  course_id = p_course_id;

        -- step 2: how many Active enrollments it already has
        SELECT COUNT(*)
        INTO   v_taken
        FROM   enrollments
        WHERE  course_id = p_course_id
        AND    status    = reg_constants_pkg.c_status_active;

        RETURN v_max - v_taken;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;   -- course does not exist
    END seats_left;

    -- -------------------------------------------
    -- FUNCTION: seats_left (version 2)
    -- Purpose : free seats, found by course code
    -- Params  : p_course_code IN VARCHAR2
    -- Returns : same as version 1, NULL if code not found
    -- Rules   : R3
    -- -------------------------------------------
    FUNCTION seats_left(p_course_code VARCHAR2) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        -- turn the code into an ID ('cs202 ' also works)
        SELECT course_id
        INTO   v_course_id
        FROM   courses
        WHERE  course_code = UPPER(TRIM(p_course_code));

        -- v_course_id is a NUMBER, so this calls version 1
        RETURN seats_left(v_course_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;   -- no course with that code
    END seats_left;

    -- -------------------------------------------
    -- FUNCTION: format_rwf
    -- Purpose : shows an amount as money text
    -- Params  : p_amount IN NUMBER
    -- Returns : e.g. 'RWF 1,500,000' (NULL stays NULL)
    -- Rules   : R10 (currency)
    -- -------------------------------------------
    FUNCTION format_rwf(p_amount NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN NULL;
        END IF;

        -- FM removes the padding spaces TO_CHAR normally adds
        RETURN reg_constants_pkg.c_currency || ' '
            || TO_CHAR(p_amount, 'FM999,999,999,990');
    END format_rwf;

END reg_util_pkg;
/

SET LINESIZE 200
SET PAGESIZE 50
COLUMN name_v1        FORMAT A16
COLUMN name_v2        FORMAT A16
COLUMN letter         FORMAT A6
COLUMN course_fee     FORMAT A14
COLUMN grade_null     FORMAT A10
COLUMN unknown_id     FORMAT A16
COLUMN cleaned        FORMAT A16
COLUMN money          FORMAT A14


SELECT e.enrollment_id,
       reg_util_pkg.student_name(e.student_id)              AS name_v1,
       reg_util_pkg.student_name(s.first_name, s.last_name) AS name_v2,
       c.course_code,
       e.score,
       reg_util_pkg.round_score(e.score)                    AS rounded,
       reg_util_pkg.letter_grade(e.score)                   AS letter,
       reg_util_pkg.seats_left(c.course_id)                 AS seats_v1,
       reg_util_pkg.seats_left(c.course_code)               AS seats_v2,
       reg_util_pkg.format_rwf(c.credits * 150000)          AS course_fee
FROM   enrollments e
JOIN   students    s ON s.student_id = e.student_id
JOIN   courses     c ON c.course_id  = e.course_id
WHERE  e.enrollment_id <= 10
ORDER  BY e.enrollment_id;

-- -------------------------------------------
-- Test 2: edge cases (not-found values, NULL, rounding)
-- -------------------------------------------
SELECT reg_util_pkg.round_score(87.3)            AS r_87_3,
       reg_util_pkg.round_score(91.2)            AS r_91_2,
       reg_util_pkg.letter_grade(NULL)           AS grade_null,
       reg_util_pkg.student_name(9999)           AS unknown_id,
       reg_util_pkg.student_name('  aLiCe ', 'joHNson') AS cleaned,
       reg_util_pkg.seats_left(999)              AS no_course_id,
       reg_util_pkg.seats_left('XX999')          AS no_course_code,
       reg_util_pkg.format_rwf(1500000)          AS money
FROM   dual;