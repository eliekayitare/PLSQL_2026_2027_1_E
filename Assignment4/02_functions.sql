-- ============================================================================
-- SCRIPT  : 02_functions.sql
-- PURPOSE : Phase 1 - Helper Functions for AUCA Registrar Module
-- AUTHOR  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ============================================================================

SET SERVEROUTPUT ON;

-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
CREATE OR REPLACE FUNCTION fn_letter_grade(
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

-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : returns first and last name of a student
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 (full name, or 'Unknown student' if ID does not exist)
-- Rules   : Basic handler (NO_DATA_FOUND)
-- Author  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_name(
    p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2
IS
    v_name VARCHAR2(105);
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
-- Purpose : calculates available seats in a course
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER (max_students minus active enrollments, or NULL if not found)
-- Rules   : R3
-- Author  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
CREATE OR REPLACE FUNCTION fn_seats_left(
    p_course_id IN courses.course_id%TYPE
) RETURN NUMBER
IS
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

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : calculates average of student graded scores
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER (average rounded to 2 decimal places, or NULL if nothing graded)
-- Rules   : R7
-- Author  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_average(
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
-- Purpose : checks all eligibility rules for a student to enroll in a course
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2 ('OK' or failure reason)
-- Rules   : R1, R2, R3, R4
-- Author  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
CREATE OR REPLACE FUNCTION fn_can_enroll(
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2
IS
    v_status      students.status%TYPE;
    v_gpa         students.gpa%TYPE;
    v_code        courses.course_code%TYPE;
    v_enrolled    NUMBER;
    v_seats       NUMBER;
    v_first_digit VARCHAR2(1);
BEGIN
    -- 1. Check if student exists
    BEGIN
        SELECT status, gpa
        INTO v_status, v_gpa
        FROM students
        WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    -- 2. Rule R1: Student status must be Active
    IF v_status <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- 3. Check if course exists
    BEGIN
        SELECT course_code
        INTO v_code
        FROM courses
        WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- 4. Rule R2: Check if already enrolled
    SELECT COUNT(*)
    INTO v_enrolled
    FROM enrollments
    WHERE student_id = p_student_id
      AND course_id = p_course_id;

    IF v_enrolled > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- 5. Rule R3: Check course capacity (use fn_seats_left)
    v_seats := fn_seats_left(p_course_id);
    IF v_seats IS NULL OR v_seats <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- 6. Rule R4: 500-level courses require GPA of at least 3.0
    v_first_digit := SUBSTR(REGEXP_SUBSTR(v_code, '[0-9]+'), 1, 1);
    IF v_first_digit = '5' THEN
        IF v_gpa IS NULL OR v_gpa < 3.0 THEN
            RETURN 'GPA TOO LOW';
        END IF;
    END IF;

    -- All checks passed
    RETURN 'OK';
END fn_can_enroll;
/

-- Verification: Call each function at least once in a plain query
SELECT fn_student_name(e.student_id)    AS student_name,
       c.course_code                    AS course_code,
       e.score                          AS score,
       fn_letter_grade(e.score)         AS grade,
       fn_seats_left(c.course_id)       AS seats_left,
       fn_student_average(e.student_id) AS student_avg,
       fn_can_enroll(e.student_id, 103) AS can_enroll_cs202
FROM enrollments e
JOIN courses c ON e.course_id = c.course_id
WHERE e.student_id IN (1001, 1010, 1016, 1020)
  AND ROWNUM <= 8;
