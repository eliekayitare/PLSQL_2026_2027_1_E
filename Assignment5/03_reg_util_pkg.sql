--------------------------------------------------------------------------------
-- SCRIPT: 03_reg_util_pkg.sql
-- PURPOSE: Phase 2 - Shared utility functions and overloading.
-- AUTHOR: Jean D'Amour Ndagijimana | ID: 20251SEN017
--------------------------------------------------------------------------------

SET SERVEROUTPUT ON;

CREATE OR REPLACE PACKAGE reg_util_pkg AS
FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2;
FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER;
FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2;
FUNCTION student_name(p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) RETURN VARCHAR2;
FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER;
FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER;
FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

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

FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
BEGIN
IF p_score IS NULL THEN
RETURN NULL;
END IF;
RETURN ROUND(p_score * (1 / reg_constants_pkg.c_round_step)) / (1 / reg_constants_pkg.c_round_step);
END round_score;

FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS
v_name VARCHAR2(100);
BEGIN
SELECT first_name || ' ' || last_name INTO v_name FROM students WHERE student_id = p_student_id;
RETURN v_name;
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN 'Unknown student';
END student_name;

FUNCTION student_name(p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) RETURN VARCHAR2 IS
BEGIN
RETURN INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name));
END student_name;

FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS
v_max courses.max_students%TYPE;
v_active NUMBER;
BEGIN
SELECT max_students INTO v_max
FROM courses
WHERE course_id = p_course_id;

SELECT COUNT(*) INTO v_active
FROM enrollments
WHERE course_id = p_course_id
AND status = reg_constants_pkg.c_status_active;

RETURN v_max - v_active;
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN NULL;
END seats_left;

FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER IS
v_course_id courses.course_id%TYPE;
BEGIN
SELECT course_id INTO v_course_id FROM courses WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));

-- Calls version 1 as required
RETURN seats_left(v_course_id);
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN NULL;
END seats_left;

FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
BEGIN
RETURN 'RWF ' || TO_CHAR(NVL(p_amount, 0), 'FM999,999,999');
END format_rwf;

END reg_util_pkg;
/

-- Verification query testing all helper functions on real rows
SELECT s.student_id,reg_util_pkg.student_name(s.student_id) AS fn_name,reg_util_pkg.student_name(s.first_name, s.last_name) AS fn_name2,reg_util_pkg.letter_grade(87.3) AS ltr,
reg_util_pkg.round_score(87.3) AS rnd,reg_util_pkg.format_rwf(1500000) AS rwf_fmt,c.course_code,reg_util_pkg.seats_left(c.course_id) AS seats_id,reg_util_pkg.seats_left(c.course_code) AS seats_code
FROM students s CROSS JOIN courses c WHERE ROWNUM <= 3;