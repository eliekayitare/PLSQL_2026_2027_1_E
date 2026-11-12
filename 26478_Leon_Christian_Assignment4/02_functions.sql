-- ============================================================================
-- PHASE 1: Helper Functions
-- Student: Leon Christian | ID: 26478
-- Assignment 4: The AUCA Registrar Module
-- ============================================================================

SET SERVEROUTPUT ON;

-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose: Converts a numeric score to a letter grade based on Rule R6.
-- Params : p_score IN NUMBER
-- Returns: VARCHAR2 ('A', 'B', 'C', 'D', 'F'), or NULL if p_score IS NULL
-- Rules  : R6
-- Author : Leon Christian | ID: 26478
-- ===========================================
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
END fn_letter_grade;
/

-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose: Returns the full name of a student given their ID.
-- Params : p_student_id IN students.student_id%TYPE
-- Returns: VARCHAR2 (First Last), or 'Unknown student' if ID not found
-- Rules  : N/A (Lookup helper)
-- Author : Leon Christian | ID: 26478
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_name(p_student_id IN students.student_id%TYPE) 
RETURN VARCHAR2 IS
    v_name VARCHAR2(61); -- 30 + space + 30 = 61 max length
BEGIN
    SELECT first_name || ' ' || last_name INTO v_name
    FROM students WHERE student_id = p_student_id;
    
    RETURN v_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END fn_student_name;
/

-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose: Calculates remaining active seats in a course.
-- Params : p_course_id IN courses.course_id%TYPE
-- Returns: NUMBER (seats left), or NULL if course does not exist
-- Rules  : R3 (Active enrollments only)
-- Author : Leon Christian | ID: 26478
-- ===========================================
CREATE OR REPLACE FUNCTION fn_seats_left(p_course_id IN courses.course_id%TYPE) 
RETURN NUMBER IS
    v_max      courses.max_students%TYPE;
    v_active   NUMBER;
BEGIN
    SELECT max_students INTO v_max 
    FROM courses WHERE course_id = p_course_id;
    
    SELECT COUNT(*) INTO v_active 
    FROM enrollments 
    WHERE course_id = p_course_id AND status = 'Active';
    
    RETURN v_max - v_active;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END fn_seats_left;
/

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose: Calculates a student's average graded score per Rule R7.
-- Params : p_student_id IN students.student_id%TYPE
-- Returns: NUMBER (avg score rounded to 2 decimals), or NULL if no graded courses
-- Rules  : R7 (Only graded scores count)
-- Author : Leon Christian | ID: 26478
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_average(p_student_id IN students.student_id%TYPE) 
RETURN NUMBER IS
    v_avg NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2) INTO v_avg
    FROM enrollments 
    WHERE student_id = p_student_id AND score IS NOT NULL;
    
    RETURN v_avg;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END fn_student_average;
/

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose: Validates if a student can enroll in a course based on business rules.
-- Params : p_student_id IN students.student_id%TYPE
--          p_course_id  IN courses.course_id%TYPE
-- Returns: VARCHAR2 ('OK' or rejection reason)
-- Rules  : R1, R2, R3, R4
-- Note   : Returns VARCHAR2 because BOOLEAN cannot be used in SQL SELECT statements.
-- Author : Leon Christian | ID: 26478
-- ===========================================
CREATE OR REPLACE FUNCTION fn_can_enroll(
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2 IS
    v_status     students.status%TYPE;
    v_gpa        students.gpa%TYPE;
    v_exists     NUMBER;
    v_seats      NUMBER;
    v_course_num NUMBER;
BEGIN
    -- Check 1: Student exists and is Active (R1)
    BEGIN
        SELECT status, gpa INTO v_status, v_gpa
        FROM students WHERE student_id = p_student_id;
        
        IF v_status != 'Active' THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;
    
    -- Check 2: Course exists and extract its level
    BEGIN
        SELECT TO_NUMBER(SUBSTR(course_code, 3)) INTO v_course_num
        FROM courses WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;
    
    -- Check 3: Already enrolled (R2)
    SELECT COUNT(*) INTO v_exists
    FROM enrollments 
    WHERE student_id = p_student_id AND course_id = p_course_id;
    
    IF v_exists > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;
    
    -- Check 4: Seats available (R3)
    v_seats := fn_seats_left(p_course_id);
    IF v_seats <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;
    
    -- Check 5: GPA requirement for 500-level courses (R4)
    IF v_course_num >= 500 AND v_gpa < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;
    
    RETURN 'OK';
END fn_can_enroll;
/

-- ===========================================
-- VERIFICATION QUERIES
-- Proves all functions work inside SQL statements as required.
-- ===========================================

-- Test fn_letter_grade
SELECT DISTINCT score, fn_letter_grade(score) AS letter_grade 
FROM enrollments WHERE score IS NOT NULL AND ROWNUM <= 5;

-- Test fn_student_name
SELECT student_id, fn_student_name(student_id) AS full_name 
FROM students WHERE ROWNUM <= 3;

-- Test fn_seats_left
SELECT course_code, fn_seats_left(course_id) AS seats_remaining 
FROM courses WHERE ROWNUM <= 5;

-- Test fn_student_average
SELECT student_id, fn_student_average(student_id) AS avg_score 
FROM students WHERE student_id IN (1001, 1002, 1003);

-- Test fn_can_enroll
SELECT student_id, course_id, fn_can_enroll(student_id, course_id) AS enrollment_check
FROM (SELECT 1001 AS student_id, 101 AS course_id FROM dual UNION ALL
      SELECT 9999, 101 FROM dual UNION ALL
      SELECT 1001, 999 FROM dual);

-- BEGIN
--     SELECT TO_NUMBER(SUBSTR(course_code, 3)) INTO v_course_num
--     FROM courses WHERE course_id = p_course_id;
-- EXCEPTION
--     WHEN OTHERS THEN v_course_num := 0; -- Treat non-numeric codes as non-500-level
-- END;
-- /