-- ============================================================================
-- Script : 02_functions.sql
-- Phase  : Phase 1 - Helper Functions (20 pts)
-- Purpose: Creates the five read-only stored functions for the AUCA Registrar
--          Module and proves they can be invoked inside SQL queries.
-- Author : [Muhire Daddy]  ID: [29637]
-- ============================================================================

-- ============================================================================
-- FUNCTION: fn_letter_grade
-- Purpose : Converts a numeric score to a letter grade (A-F)
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author   : [Muhire Daddy]  ID: [29637]
-- ============================================================================
CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER
) RETURN VARCHAR2
IS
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

-- ============================================================================
-- FUNCTION: fn_student_name
-- Purpose : Returns a student's full name ('First Last')
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 full name, or 'Unknown student' if ID does not exist
-- Rules   : Helper lookup
-- Author   : [Muhire Daddy]  ID: [29637]
-- ============================================================================
CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2
IS
    v_full_name VARCHAR2(120);
BEGIN
    SELECT first_name || ' ' || last_name
    INTO v_full_name
    FROM students
    WHERE student_id = p_student_id;

    RETURN v_full_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END fn_student_name;
/

-- ============================================================================
-- FUNCTION: fn_seats_left
-- Purpose : Calculates available seats remaining in a course
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER (max_capacity minus Active enrollments), or NULL if course
--           does not exist
-- Rules   : R3
-- Author   : [Muhire Daddy]  ID: [29637]
-- ============================================================================
CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
) RETURN NUMBER
IS
    v_max_capacity courses.max_capacity%TYPE;
    v_active_count NUMBER;
BEGIN
    SELECT max_capacity
    INTO v_max_capacity
    FROM courses
    WHERE course_id = p_course_id;

    SELECT COUNT(*)
    INTO v_active_count
    FROM enrollments
    WHERE course_id = p_course_id
      AND status = 'Active';

    RETURN v_max_capacity - v_active_count;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END fn_seats_left;
/

-- ============================================================================
-- FUNCTION: fn_student_average
-- Purpose : Computes the average of a student's graded scores (2 decimals)
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER average rounded to 2 decimal places, or NULL if nothing
--           is graded
-- Rules   : R7
-- Author   : [Muhire Daddy]  ID: [29637]
-- ============================================================================
CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN students.student_id%TYPE
) RETURN NUMBER
IS
    v_avg_score NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2)
    INTO v_avg_score
    FROM enrollments
    WHERE student_id = p_student_id
      AND score IS NOT NULL;

    RETURN v_avg_score;
END fn_student_average;
/

-- ============================================================================
-- FUNCTION: fn_can_enroll
-- Purpose : Validates whether a student can enroll in a course
-- Params  : p_student_id IN students.student_id%TYPE,
--           p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2 ('OK', or the first rule that fails in exact order)
-- Rules   : R1, R2, R3 (reuses fn_seats_left), R4
-- Author   : [Muhire Daddy]  ID: [29637]
-- ============================================================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2
IS
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
    v_already_count  NUMBER;
    v_course_num     VARCHAR2(10);
BEGIN
    -- 1. Check if student exists and is Active (R1)
    BEGIN
        SELECT status, gpa
        INTO v_student_status, v_student_gpa
        FROM students
        WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    IF v_student_status <> 'Active' OR v_student_status IS NULL THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- 2. Check if course exists
    BEGIN
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- 3. Check if already enrolled (R2)
    SELECT COUNT(*)
    INTO v_already_count
    FROM enrollments
    WHERE student_id = p_student_id
      AND course_id = p_course_id;

    IF v_already_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- 4. Check if course has seats left (R3 - reuse fn_seats_left)
    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- 5. Check 500-level GPA requirement (R4: first digit of course number is '5')
    v_course_num := REGEXP_SUBSTR(v_course_code, '[0-9]+');
    IF SUBSTR(v_course_num, 1, 1) = '5' AND NVL(v_student_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END fn_can_enroll;
/

-- ============================================================================
-- SQL Verification Query: Calls all 5 functions on real rows
-- ============================================================================
SELECT 
    e.enrollment_id,
    e.student_id,
    fn_student_name(e.student_id)      AS student_name,
    c.course_code,
    fn_seats_left(c.course_id)         AS seats_left,
    e.score,
    fn_letter_grade(e.score)           AS letter_grade,
    fn_student_average(e.student_id)   AS student_avg,
    fn_can_enroll(e.student_id, 110)   AS can_enroll_cs501
FROM enrollments e
JOIN courses c ON e.course_id = c.course_id
WHERE e.enrollment_id <= 10
ORDER BY e.enrollment_id;