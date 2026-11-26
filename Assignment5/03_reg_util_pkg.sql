-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared functions (grades, rounding, names, seats, money format); none changes data
-- Public  : letter_grade, round_score, student_name (2 versions), seats_left (2 versions), format_rwf
-- Author  : Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================

CREATE OR REPLACE PACKAGE reg_util_pkg AS
FUNCTION letter_grade  (p_score IN NUMBER) RETURN VARCHAR2;
FUNCTION round_score   (p_score IN NUMBER) RETURN NUMBER;
FUNCTION student_name  (p_student_id IN NUMBER) RETURN VARCHAR2;
FUNCTION student_name  (p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) RETURN VARCHAR2;
FUNCTION seats_left    (p_course_id IN NUMBER) RETURN NUMBER;
FUNCTION seats_left    (p_course_code IN VARCHAR2) RETURN NUMBER;
FUNCTION format_rwf    (p_amount IN NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

    -- ---------------------------------------------
    -- letter_grade | Purpose: score to letter | Params: p_score IN | Returns: A-F or NULL | Rules: R6
    -- ---------------------------------------------
    FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE
WHEN p_score IS NULL                         
THEN NULL
WHEN p_score >= reg_constants_pkg.c_grade_a_min THEN 'A'
WHEN p_score >= reg_constants_pkg.c_grade_b_min THEN 'B'
WHEN p_score >= reg_constants_pkg.c_grade_c_min THEN 'C'
WHEN p_score >= reg_constants_pkg.c_grade_d_min THEN 'D'
ELSE 'F'
END;
END letter_grade;

    -- ---------------------------------------------
    -- round_score | Purpose: round to nearest step | Params: p_score IN | Returns: NUMBER | Rules: R5
    -- ---------------------------------------------
FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER IS
BEGIN
        RETURN ROUND(p_score / reg_constants_pkg.c_score_step) * reg_constants_pkg.c_score_step;
    END round_score;

    -- ---------------------------------------------
    -- student_name (version 1) | Params: p_student_id IN | Returns: 'First Last' or 'Unknown student'
    -- ---------------------------------------------
    FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2 IS
        v_name VARCHAR2(200);
    BEGIN
SELECT first_name || ' ' || last_name INTO v_name
FROM   students
WHERE  student_id = p_student_id;
RETURN v_name;
EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN 'Unknown student';
    END student_name;

    -- ---------------------------------------------
    -- student_name (version 2) | Params: first and last name IN | Returns: trimmed name in proper case
    -- ---------------------------------------------
    FUNCTION student_name (p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name));
    END student_name;

    -- ---------------------------------------------
    -- seats_left (version 1) | Params: p_course_id IN | Returns: free seats, NULL if no course | Rules: R3
    -- ---------------------------------------------
    FUNCTION seats_left (p_course_id IN NUMBER) RETURN NUMBER IS
        v_max    courses.max_students%TYPE;
        v_active NUMBER;
    BEGIN
SELECT max_students INTO v_max FROM courses WHERE course_id = p_course_id;
SELECT COUNT(*) INTO v_active
FROM   enrollments
WHERE  course_id = p_course_id
AND  status = reg_constants_pkg.c_enrollment_active;
        
RETURN v_max - v_active;
EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN NULL;
    END seats_left;

    -- ---------------------------------------------
    -- seats_left (version 2) | Params: p_course_code IN | Returns: same as version 1, found by code
    -- ---------------------------------------------
    FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id INTO v_course_id FROM courses WHERE course_code = p_course_code;
        -- reuse version 1 instead of repeating the calculation
        RETURN seats_left(v_course_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN NULL;
    END seats_left;

    -- ---------------------------------------------
    -- format_rwf | Params: p_amount IN | Returns: text such as 'RWF 1,500,000'
    -- ---------------------------------------------
    FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        RETURN 'RWF ' || TO_CHAR(p_amount, 'FM999,999,999,990');
    END format_rwf;

END reg_util_pkg;
/

-- ===========================================
-- PHASE 2 TEST: every function called inside SELECT statements on real rows
-- ===========================================
SELECT enrollment_id, score,
       reg_util_pkg.letter_grade(score) AS letter_grade,
       reg_util_pkg.round_score(score)  AS rounded_score
FROM   enrollments
WHERE  enrollment_id <= 10
ORDER  BY enrollment_id;

SELECT student_id,
       reg_util_pkg.student_name(student_id)            AS name_by_id,
       reg_util_pkg.student_name(first_name, last_name) AS name_by_parts
FROM   students
WHERE  student_id BETWEEN 1001 AND 1005
UNION ALL
SELECT 9999, reg_util_pkg.student_name(9999), NULL FROM dual;

SELECT course_id, course_code,
       reg_util_pkg.seats_left(course_id)   AS seats_by_id,
       reg_util_pkg.seats_left(course_code) AS seats_by_code
FROM   courses
ORDER  BY course_code;

SELECT reg_util_pkg.seats_left(999) AS unknown_id, reg_util_pkg.seats_left('XX999') AS unknown_code FROM dual;

SELECT reg_util_pkg.format_rwf(1500000) AS formatted_amount FROM dual;