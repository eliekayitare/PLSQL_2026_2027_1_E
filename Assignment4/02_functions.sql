-- ========================================================
-- SCRIPT : 02_functions.sql
-- PURPOSE: Create standalone helper functions with documentation headers
-- AUTHOR : Shema Cedric | ID: 29545
-- ========================================================

SET SERVEROUTPUT ON;
SET DEFINE OFF;

-- ========================================================
-- FUNCTION: fn_letter_grade
-- Purpose : Converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- ========================================================
CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER
) RETURN VARCHAR2 IS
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
END fn_letter_grade;
/

-- ========================================================
-- FUNCTION: fn_student_name
-- Purpose : Returns the full name of a student given their ID
-- Params  : p_student_id IN NUMBER
-- Returns : VARCHAR2 (Full student name or 'Unknown student')
-- Rules   : R1
-- ========================================================
CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN NUMBER
) RETURN VARCHAR2 IS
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
END fn_student_name;
/

-- ========================================================
-- FUNCTION: fn_seats_left
-- Purpose : Calculates the remaining available seats for a course
-- Params  : p_course_id IN NUMBER
-- Returns : NUMBER (Remaining capacity)
-- Rules   : R3
-- ========================================================
CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN NUMBER
) RETURN NUMBER IS
    v_max   courses.max_students%TYPE;
    v_count NUMBER;
BEGIN
    SELECT max_students 
    INTO v_max
    FROM courses
    WHERE course_id = p_course_id;

    SELECT COUNT(*) 
    INTO v_count
    FROM enrollments
    WHERE course_id = p_course_id 
      AND status = 'Active';

    RETURN v_max - v_count;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END fn_seats_left;
/

-- ========================================================
-- FUNCTION: fn_student_average
-- Purpose : Calculates the average score of all graded courses for a student
-- Params  : p_student_id IN NUMBER
-- Returns : NUMBER (Rounded average score)
-- Rules   : R7
-- ========================================================
CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN NUMBER
) RETURN NUMBER IS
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

-- ========================================================
-- FUNCTION: fn_can_enroll
-- Purpose : Validates enrollment eligibility based on status, capacity, and prerequisites
-- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER
-- Returns : VARCHAR2 ('OK' or rejection reason)
-- Rules   : R1, R2, R3, R4
-- ========================================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER
) RETURN VARCHAR2 IS
    v_student_status students.status%TYPE;
    v_dummy          NUMBER;
    v_course_code    courses.course_code%TYPE;
    v_gpa            students.gpa%TYPE;
    v_seats          NUMBER;
BEGIN
    -- 1. Check Student Existence & Status (R1)
    BEGIN
        SELECT status, gpa 
        INTO v_student_status, v_gpa
        FROM students
        WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    IF v_student_status != 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- 2. Check Course Existence
    BEGIN
        SELECT course_code 
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- 3. Check Already Enrolled (R2)
    BEGIN
        SELECT 1 INTO v_dummy
        FROM enrollments
        WHERE student_id = p_student_id 
          AND course_id = p_course_id 
          AND status = 'Active';
        RETURN 'ALREADY ENROLLED';
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            NULL;
    END;

    -- 4. Check Course Capacity (R3, using fn_seats_left)
    v_seats := fn_seats_left(p_course_id);
    IF v_seats IS NULL OR v_seats <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- 5. Check 500-level Course GPA Requirement (R4)
    IF SUBSTR(v_course_code, 3, 1) = '5' THEN
        IF v_gpa < 3.0 THEN
            RETURN 'GPA TOO LOW';
        END IF;
    END IF;

    RETURN 'OK';
END fn_can_enroll;
/