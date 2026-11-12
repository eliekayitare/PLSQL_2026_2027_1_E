-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
CREATE OR REPLACE FUNCTION fn_letter_grade (
p_score IN enrollments.score%TYPE
) RETURN VARCHAR2
IS
BEGIN
RETURN CASE
WHEN p_score IS NULL THEN NULL
WHEN p_score >= 90   THEN 'A'
WHEN p_score >= 80   THEN 'B'
WHEN p_score >= 70   THEN 'C'
WHEN p_score >= 60   THEN 'D'
ELSE 
'F'
END;
END fn_letter_grade;
/

-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : returns the first and last name of a student
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 'First Last', or 'Unknown student' if the ID does not exist
-- Rules   : none (helper)
-- Author  : Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_name (
p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2
IS
v_name VARCHAR2(200);
BEGIN
SELECT first_name || ' ' || last_name
INTO v_name
FROM students
WHERE student_id = p_student_id;
RETURN v_name;
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN 'Unknown student';
END fn_student_name;
/

-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : seats still free in a course (max_students minus Active enrollments)
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER, or NULL if the course does not exist
-- Rules   : R3
-- Author  : Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
CREATE OR REPLACE FUNCTION fn_seats_left (
 p_course_id IN courses.course_id%TYPE
) RETURN NUMBER
IS
v_max    courses.max_students%TYPE;
v_active NUMBER;
BEGIN
SELECT max_students
INTO v_max
FROM courses
WHERE course_id = p_course_id;

SELECT COUNT(*)
INTO v_active
FROM enrollments
WHERE course_id = p_course_id
AND status = 'Active';

RETURN v_max - v_active;
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN NULL;
END fn_seats_left;
/

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : average of a student's graded scores
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER rounded to 2 decimals, or NULL if nothing is graded
-- Rules   : R7 (input to the GPA formula)
-- Author  : Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_average (
p_student_id IN students.student_id%TYPE
) RETURN NUMBER
IS
v_avg NUMBER;
BEGIN
SELECT ROUND(AVG(score), 2)
INTO v_avg
FROM enrollments
WHERE student_id = p_student_id
AND score IS NOT NULL;
RETURN v_avg;
END fn_student_average;
/

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : decides whether a student may enroll in a course
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2: 'OK' or the first failing check, in this order:
--           'STUDENT NOT FOUND', 'STUDENT NOT ACTIVE', 'COURSE NOT FOUND',
--           'ALREADY ENROLLED', 'COURSE FULL', 'GPA TOO LOW'
-- Rules   : R1, R2, R3, R4
-- Author  : Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
p_student_id IN students.student_id%TYPE,
 p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2
IS
v_status  students.status%TYPE;
v_gpa students.gpa%TYPE;
v_code courses.course_code%TYPE;
v_count NUMBER;
v_seats NUMBER;
v_level NUMBER;
c_min_gpa CONSTANT NUMBER := 3.0;   
BEGIN

BEGIN
SELECT status, gpa
INTO v_status, v_gpa
FROM students
WHERE student_id = p_student_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
END;


IF v_status IS NULL OR v_status <> 'Active' THEN
RETURN 'STUDENT NOT ACTIVE';
 END IF;

BEGIN
SELECT course_code
INTO   v_code
FROM   courses
WHERE  course_id = p_course_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
END;


SELECT COUNT(*)
INTO v_count
FROM enrollments
WHERE student_id = p_student_id
AND  course_id  = p_course_id;
IF v_count > 0 THEN
RETURN 'ALREADY ENROLLED';
END IF;


v_seats := fn_seats_left(p_course_id);
IF v_seats <= 0 THEN
RETURN 'COURSE FULL';
END IF;

v_level := TO_NUMBER(SUBSTR(REGEXP_SUBSTR(v_code, '[0-9]+'), 1, 1));
IF v_level = 5 AND NVL(v_gpa, 0) < c_min_gpa THEN
RETURN 'GPA TOO LOW';
END IF;
RETURN 'OK';
END fn_can_enroll;
/
-- ===========================================
-- PHASE 1: proof that the functions work inside SELECT statements
-- Author  : Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
-- fn_letter_grade on real enrollment rows (a NULL score returns NULL)
SELECT enrollment_id, score, fn_letter_grade(score) AS letter_grade
FROM   enrollments
ORDER  BY enrollment_id
FETCH FIRST 10 ROWS ONLY;

-- fn_student_name on real students, plus an ID that does not exist
SELECT student_id, fn_student_name(student_id) AS student_name
FROM   students
WHERE  student_id BETWEEN 1001 AND 1005
UNION ALL
SELECT 9999, fn_student_name(9999) FROM dual;

-- fn_seats_left on every course, plus an unknown course (returns NULL)
SELECT course_code, max_students, fn_seats_left(course_id) AS seats_left
FROM   courses
ORDER  BY course_code;
SELECT 999 AS course_id, fn_seats_left(999) AS seats_left FROM dual;

-- fn_student_average on real students
SELECT student_id, fn_student_average(student_id) AS average_score
FROM   students
WHERE  student_id BETWEEN 1001 AND 1010
ORDER  BY student_id;

-- fn_can_enroll on the Registration Day requests, to preview each answer
SELECT 1010 AS student_id, 103 AS course_id, fn_can_enroll(1010, 103) AS result FROM dual
UNION ALL SELECT 1001, 101, fn_can_enroll(1001, 101) FROM dual
UNION ALL SELECT 1016, 110, fn_can_enroll(1016, 110) FROM dual
UNION ALL SELECT 9999, 101, fn_can_enroll(9999, 101) FROM dual
UNION ALL SELECT 1030, 999, fn_can_enroll(1030, 999) FROM dual;