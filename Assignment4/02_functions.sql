-- AUCA INSY 8311 - Assignment 4
-- PHASE 1: helper functions
SET SERVEROUTPUT ON
SET DEFINE OFF

-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : Converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), NULL for NULL score
-- Rules   : R6
-- Author  : Mugabe Alexis | ID: 20251SEN154
-- ===========================================
CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER
) RETURN VARCHAR2
IS
BEGIN
    IF p_score IS NULL THEN RETURN NULL;
    ELSIF p_score >= 90 THEN RETURN 'A';
    ELSIF p_score >= 80 THEN RETURN 'B';
    ELSIF p_score >= 70 THEN RETURN 'C';
    ELSIF p_score >= 60 THEN RETURN 'D';
    ELSE RETURN 'F';
    END IF;
END;
/

-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : Returns a student's full name
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2; Unknown student if absent
-- Rules   : Supports R1/R8 messages
-- Author  : Mugabe Alexis | ID: 20251SEN154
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
    WHEN NO_DATA_FOUND THEN RETURN 'Unknown student';
END;
/

-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : Calculates remaining course capacity
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER; NULL if course absent
-- Rules   : R3
-- Author  : Mugabe Alexis | ID: 20251SEN154
-- ===========================================
CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
) RETURN NUMBER
IS
    v_max courses.max_students%TYPE;
    v_active NUMBER;
BEGIN
    SELECT max_students INTO v_max
      FROM courses WHERE course_id = p_course_id;

    SELECT COUNT(*) INTO v_active
      FROM enrollments
     WHERE course_id = p_course_id
       AND status = 'Active';

    RETURN v_max - v_active;
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
END;
/

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : Average of a student's graded scores
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER rounded to 2 decimals; NULL if none
-- Rules   : R7
-- Author  : Mugabe Alexis | ID: 20251SEN154
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN students.student_id%TYPE
) RETURN NUMBER
IS
    v_average NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2)
      INTO v_average
      FROM enrollments
     WHERE student_id = p_student_id
       AND score IS NOT NULL;
    RETURN v_average;
END;
/

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : Checks enrollment eligibility in required order
-- Params  : p_student_id IN, p_course_id IN
-- Returns : VARCHAR2 status/reason
-- Rules   : R1, R2, R3, R4
-- Author  : Mugabe Alexis | ID: 20251SEN154
-- ===========================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2
IS
    v_status students.status%TYPE;
    v_course_code courses.course_code%TYPE;
    v_gpa students.gpa%TYPE;
BEGIN
    BEGIN
        SELECT status, gpa INTO v_status, v_gpa
          FROM students WHERE student_id = p_student_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
        RETURN 'STUDENT NOT FOUND';
    END;

    IF v_status <> 'Active' THEN RETURN 'STUDENT NOT ACTIVE'; END IF;

    BEGIN
        SELECT course_code INTO v_course_code
          FROM courses WHERE course_id = p_course_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
        RETURN 'COURSE NOT FOUND';
    END;

    DECLARE
        v_count NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_count
          FROM enrollments
         WHERE student_id = p_student_id
           AND course_id = p_course_id;
        IF v_count > 0 THEN RETURN 'ALREADY ENROLLED'; END IF;
    END;

    IF fn_seats_left(p_course_id) <= 0 THEN RETURN 'COURSE FULL'; END IF;

    IF SUBSTR(v_course_code, 1, 1) = '5' AND NVL(v_gpa, 0) < 3.0
    THEN RETURN 'GPA TOO LOW'; END IF;

    RETURN 'OK';
END;
/

PROMPT === FUNCTION TESTS ON EXISTING ROWS ===
SELECT course_code, fn_seats_left(course_id) AS seats_left
FROM courses;

SELECT student_id, fn_student_name(student_id) AS student_name,
       fn_student_average(student_id) AS average_score
FROM students
WHERE ROWNUM <= 10;

SELECT enrollment_id, score, fn_letter_grade(score) AS letter_grade
FROM enrollments
WHERE ROWNUM <= 10;

SELECT student_id, course_id, fn_can_enroll(student_id, course_id) AS eligibility
FROM enrollments
WHERE ROWNUM <= 10;
