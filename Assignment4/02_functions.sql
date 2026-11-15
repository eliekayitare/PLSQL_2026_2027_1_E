-- =========================================================================
-- SCRIPT: 02_functions.sql
-- Phase 1: Helper Functions
-- Student: NIYONKURU Patrick | ID: 20251SEN018
-- =========================================================================

-- =========================================================================
-- FUNCTION: fn_letter_grade
-- Purpose: Converts a score to a letter grade based on Rule R6
-- Params : p_score IN NUMBER
-- Returns: VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules  : R6
-- =========================================================================
SET SERVEROUTPUT ON
CREATE OR REPLACE FUNCTION fn_letter_grade (p_score IN NUMBER) RETURN VARCHAR2 IS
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


-- =========================================================================
-- FUNCTION: fn_student_name
-- Purpose: Returns full name of student or 'Unknown student' if not found
-- Params : p_student_id IN students.student_id%TYPE
-- Returns: VARCHAR2
-- =========================================================================
CREATE OR REPLACE FUNCTION fn_student_name (p_student_id IN students.student_id%TYPE) RETURN VARCHAR2 IS v_name VARCHAR2(101);
BEGIN
SELECT first_name || ' ' || last_name INTO v_name FROM students WHERE student_id = p_student_id;
RETURN v_name;
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN 'Unknown student';
END;
/


-- =========================================================================
-- FUNCTION: fn_seats_left
-- Purpose: Returns remaining active seats in a course; NULL if not found
-- Params : p_course_id IN courses.course_id%TYPE
-- Returns: NUMBER
-- Rules  : R3
-- =========================================================================
CREATE OR REPLACE FUNCTION fn_seats_left (p_course_id IN courses.course_id%TYPE) RETURN NUMBER IS 
v_max courses.max_students%TYPE;
v_enrolled  NUMBER;
BEGIN
SELECT max_students INTO v_max FROM courses WHERE course_id = p_course_id;

SELECT COUNT(*) INTO v_enrolled FROM enrollments WHERE course_id = p_course_id AND status = 'Active';
RETURN v_max - v_enrolled;
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN NULL;
END;
/


-- =========================================================================
-- FUNCTION: fn_student_average
-- Purpose: Calculates average of student's graded scores (2 decimal places)
-- Params : p_student_id IN students.student_id%TYPE
-- Returns: NUMBER
-- =========================================================================
CREATE OR REPLACE FUNCTION fn_student_average (p_student_id IN students.student_id%TYPE) 
RETURN NUMBER IS
v_avg NUMBER;
BEGIN SELECT ROUND(AVG(score), 2) INTO v_avg FROM enrollments WHERE student_id = p_student_id AND score IS NOT NULL;
RETURN v_avg;
END;
/


-- =========================================================================
-- FUNCTION: fn_can_enroll
-- Purpose: Validates enrollment eligibility against business rules R1-R4
-- Params : p_student_id IN, p_course_id IN
-- Returns: VARCHAR2 ('OK' or failure reason)
-- Rules  : R1, R2, R3, R4
-- =========================================================================
CREATE OR REPLACE FUNCTION fn_can_enroll (p_student_id IN students.student_id%TYPE,p_course_id  IN courses.course_id%TYPE) RETURN VARCHAR2 IS
v_status students.status%TYPE;
v_gpa students.gpa%TYPE;
v_course_code courses.course_code%TYPE;
v_dummy NUMBER;
v_seats NUMBER;
BEGIN
-- 1. Check if student exists & get status and GPA
BEGIN
SELECT status, gpa INTO v_status, v_gpa FROM students WHERE student_id = p_student_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN 'STUDENT NOT FOUND';
END;

-- 2. Check Rule R1: Student status must be 'Active'
IF v_status <> 'Active' THEN
RETURN 'STUDENT NOT ACTIVE';
END IF;

-- 3. Check if course exists & get course code
BEGIN
SELECT course_code INTO v_course_code FROM courses WHERE course_id = p_course_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN 'COURSE NOT FOUND';
END;

-- 4. Check Rule R2: Already enrolled in the same course
BEGIN
SELECT 1 INTO v_dummy FROM enrollments WHERE student_id = p_student_id AND course_id = p_course_id;
RETURN 'ALREADY ENROLLED';
EXCEPTION
WHEN NO_DATA_FOUND THEN
NULL; -- Not enrolled yet
END;
-- 5. Check Rule R3: Course full (using fn_seats_left)
v_seats := fn_seats_left(p_course_id);
IF v_seats IS NOT NULL AND v_seats <= 0 THEN
RETURN 'COURSE FULL';
END IF;

-- 6. Check Rule R4: 500-level courses require GPA >= 3.0
-- Course code format: e.g., 'CS501' -> first digit after letters is 5
IF SUBSTR(v_course_code, 3, 1) = '5' OR SUBSTR(v_course_code, 4, 1) = '5' THEN
IF NVL(v_gpa, 0) < 3.0 THEN
RETURN 'GPA TOO LOW';
END IF;
END IF;
RETURN 'OK';
END ;
/


-- Test SELECT statement proving functions work inside SQL
SELECT c.course_code,fn_seats_left(c.course_id) AS seats_left,fn_letter_grade(88.5) AS test_grade,fn_student_name(1001) AS test_student FROM courses c WHERE ROWNUM <= 3;