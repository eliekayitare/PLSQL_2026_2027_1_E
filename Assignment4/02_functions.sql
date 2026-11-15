--------------------------------------------------------------------------------
-- SCRIPT: 02_functions.sql
-- PURPOSE: Create helper functions (fn_letter_grade, fn_student_name, fn_seats_left, fn_student_average, fn_can_enroll).
-- AUTHOR: Jean D'Amour Ndagijimana (ID: 20251SEN017)
--------------------------------------------------------------------------------

SET SERVEROUTPUT ON;

-- =============================================================================
-- FUNCTION: fn_letter_grade
-- Purpose: It converts a score to a letter grade
-- Params : p_score IN NUMBER
-- Returns: VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules  : R6
-- =============================================================================
CREATE OR REPLACE FUNCTION fn_letter_grade(p_score IN NUMBER) 
RETURN VARCHAR2 IS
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

-- =============================================================================
-- FUNCTION: fn_student_name
-- Purpose: Returns first and last name of a student; 'Unknown student' if ID not found.
-- Params : p_student_id IN students.student_id%TYPE
-- Returns: VARCHAR2
-- =============================================================================
CREATE OR REPLACE FUNCTION fn_student_name(p_student_id IN students.student_id%TYPE) 
RETURN VARCHAR2 IS
v_name VARCHAR2(100);
BEGIN
SELECT first_name || ' ' || last_name 
INTO v_name
FROM students
WHERE student_id = p_student_id;
    
RETURN v_name;
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN 'Unknown student';
END;
/

-- =============================================================================
-- FUNCTION: fn_seats_left
-- Purpose: Returns max_students minus number of Active enrollments; NULL if course missing.
-- Params : p_course_id IN courses.course_id%TYPE
-- Returns: NUMBER
-- =============================================================================
CREATE OR REPLACE FUNCTION fn_seats_left(p_course_id IN courses.course_id%TYPE) 
RETURN NUMBER IS
v_max_students courses.max_students%TYPE;
v_active_count NUMBER;
BEGIN
SELECT max_students 
INTO v_max_students
FROM courses
WHERE course_id = p_course_id;

SELECT COUNT(*) 
INTO v_active_count
FROM enrollments
WHERE course_id = p_course_id
AND status = 'Active';

RETURN v_max_students - v_active_count;
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN NULL;
END;
/

-- =============================================================================
-- FUNCTION: fn_student_average
-- Purpose: Returns average of student's graded scores, 2 decimal places; NULL if none graded.
-- Params : p_student_id IN students.student_id%TYPE
-- Returns: NUMBER
-- =============================================================================
CREATE OR REPLACE FUNCTION fn_student_average(p_student_id IN students.student_id%TYPE) 
RETURN NUMBER IS
v_avg NUMBER;
BEGIN
SELECT AVG(score)
INTO v_avg
FROM enrollments
WHERE student_id = p_student_id
AND score IS NOT NULL;

RETURN ROUND(v_avg, 2);
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN NULL;
END;
/

-- =============================================================================
-- FUNCTION: fn_can_enroll
-- Purpose: Validates enrollment rules and returns 'OK' or error string.
-- Params : p_student_id IN students.student_id%TYPE, p_course_id IN courses.course_id%TYPE
-- Returns: VARCHAR2
-- Rules  : R1, R2, R3, R4
-- =============================================================================
CREATE OR REPLACE FUNCTION fn_can_enroll(
p_student_id IN students.student_id%TYPE, 
p_course_id IN courses.course_id%TYPE
) RETURN VARCHAR2 IS
v_status students.status%TYPE;
v_course_exists NUMBER;
v_enroll_count NUMBER;
v_seats NUMBER;
v_course_code courses.course_code%TYPE;
v_gpa students.gpa%TYPE;
v_first_digit VARCHAR2(1);
BEGIN
BEGIN
SELECT status, gpa 
INTO v_status, v_gpa
FROM students
WHERE student_id = p_student_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN 'STUDENT NOT FOUND';
END;

IF v_status <> 'Active' THEN
RETURN 'STUDENT NOT ACTIVE';
END IF;

BEGIN
SELECT course_code 
INTO v_course_code
FROM courses
WHERE course_id = p_course_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN 'COURSE NOT FOUND';
END;

SELECT COUNT(*) 
INTO v_enroll_count
FROM enrollments
WHERE student_id = p_student_id
AND course_id = p_course_id;

IF v_enroll_count > 0 THEN
RETURN 'ALREADY ENROLLED';
END IF;

v_seats := fn_seats_left(p_course_id);
IF v_seats IS NOT NULL AND v_seats <= 0 THEN
RETURN 'COURSE FULL';
END IF;

v_first_digit := REGEXP_SUBSTR(v_course_code, '[0-9]');
IF v_first_digit = '5' AND NVL(v_gpa, 0) < 3.0 THEN
RETURN 'GPA TOO LOW';
END IF;

RETURN 'OK';
END;
/

-- Testing SELECT statement calling each function on real rows

SELECT s.student_id,fn_student_name(s.student_id) AS student_name,s.gpa,fn_student_average(s.student_id) AS calc_avg,c.course_id,c.course_code,
fn_seats_left(c.course_id) AS seats_left,fn_letter_grade(85.5) AS sample_letter,fn_can_enroll(s.student_id, c.course_id) AS enrollment_check
FROM students s CROSS JOIN courses c WHERE ROWNUM <= 5;