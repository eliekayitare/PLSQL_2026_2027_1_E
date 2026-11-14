-- =========================================== 
-- FUNCTION: fn_letter_grade 
-- Purpose : converts a score to a letter grade 
-- Params  : p_score IN NUMBER 
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules: R6 
-- Author  : Byiringiro Fredy | ID: 20251IMA024 
-- =========================================== 

CREATE OR REPLACE FUNCTION fn_letter_grade (p_score IN NUMBER
)RETURN VARCHAR2 IS
BEGIN
IF p_score IS NULL THEN
RETURN NULL;
ELSIF p_score >= 90 THEN
RETURN 'A';
ELSIF p_score >= 80 THEN
RETURN 'B';
ELSIF p_score >= 70 THEN
RETURN 'C';
ELSIF p_score >= 60 THEN
RETURN 'D';
ELSE
RETURN 'F';
END IF;
END;
/

-- fn_student_name
--function:this retrieve student full names
 
CREATE OR REPLACE FUNCTION fn_student_name (p_student_id IN students.student_id%TYPE
)RETURN VARCHAR2 IS
v_name VARCHAR2(50);
BEGIN
SELECT first_name || ' ' || last_name INTO v_name
FROM students WHERE student_id = p_student_id;
RETURN v_name;
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN 'Unknown student';
END;
/

-- fn_seats_left
--function: This calculate seats remaining in a course 

CREATE OR REPLACE FUNCTION fn_seats_left (
p_course_id IN courses.course_id%TYPE)RETURN NUMBER
IS
v_max_students courses.max_students%TYPE;
v_active NUMBER;
BEGIN
SELECT max_students INTO v_max_students
FROM courses WHERE course_id = p_course_id;

SELECT COUNT(*)INTO v_active
FROM enrollments WHERE course_id = p_course_id
AND status = 'Active';
RETURN v_max_students - v_active;
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN NULL;
END;
/

-- fn_student_average
-- function: calculate student average score

CREATE OR REPLACE FUNCTION fn_student_average (
p_student_id IN students.student_id%TYPE
)RETURN NUMBER IS
v_average NUMBER;
BEGIN
SELECT ROUND(AVG(score), 2) INTO v_average
FROM enrollments WHERE student_id = p_student_id
AND score IS NOT NULL;
RETURN v_average;
END;
/

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : Checks whether a student can enroll
-- Params  : p_student_id IN, p_course_id IN
-- Returns : VARCHAR2 (OK or rejection reason)
-- Rules   : R1, R2, R3, R4
-- ===========================================

CREATE OR REPLACE FUNCTION fn_can_enroll (
p_student_id IN students.student_id%TYPE,
p_course_id  IN courses.course_id%TYPE)RETURN VARCHAR2 IS
v_status students.status%TYPE;
v_gpa students.gpa%TYPE;
v_course_code courses.course_code%TYPE;
v_count NUMBER;
BEGIN
-- see if Student exists
BEGIN
SELECT status, gpa INTO v_status, v_gpa
FROM students WHERE student_id = p_student_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN 'STUDENT NOT FOUND';
END;
-- see if Student is active
IF NVL(v_status, 'UNKNOWN') <> 'Active' THEN
RETURN 'STUDENT NOT ACTIVE';
END IF;

-- Check if Course exists
BEGIN
SELECT course_code INTO v_course_code
FROM courses WHERE course_id = p_course_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN 'COURSE NOT FOUND';
END;
-- Check if No duplicate in enrollment
SELECT COUNT(*)INTO v_count
FROM enrollments
WHERE student_id = p_student_id
AND course_id = p_course_id;

IF v_count > 0 THEN
RETURN 'ALREADY ENROLLED';
END IF;
-- see if Course has available seats
IF fn_seats_left(p_course_id) <= 0 THEN
RETURN 'COURSE FULL';
END IF;

-- Check if 500-level courses require GPA >= 3.0
IF REGEXP_SUBSTR(v_course_code, '[0-9]') = '5'
AND NVL(v_gpa, 0) < 3.0 THEN
RETURN 'GPA TOO LOW';
END IF;
RETURN 'done';
END;
/


-- Query to check functions created.
 
SELECT s.student_id,
fn_student_name(s.student_id) AS student_name,
fn_letter_grade(e.score) AS letter_grade,
fn_seats_left(e.course_id) AS seats_left,
fn_student_average(s.student_id) AS average_score,
fn_can_enroll(s.student_id, e.course_id) AS enrollment_check
FROM students s JOIN enrollments e ON s.student_id = e.student_id
WHERE ROWNUM <= 10;