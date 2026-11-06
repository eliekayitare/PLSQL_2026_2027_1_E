-- ============================================================================
-- SCRIPT  : 02_functions.sql
-- PURPOSE : Standalone helper functions for letter grades, student names, seats left, average, and eligibility checks
-- AUTHOR  : Senga Samuel Beni | ID: 24002
-- RULES   : R1, R2, R3, R4, R6, R7, R9
-- ============================================================================

-- ============================================================================
-- FUNCTION: fn_letter_grade
-- Purpose : Converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : Senga Samuel Beni  ID: 24002
-- ============================================================================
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

-- ============================================================================
-- FUNCTION: fn_student_name
-- Purpose : Returns first and last name; 'Unknown student' if ID does not exist
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2
-- Rules   : N/A
-- Author  : Senga Samuel Beni  ID: 24002
-- ============================================================================
CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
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

-- ============================================================================
-- FUNCTION: fn_seats_left
-- Purpose : Returns max_students minus number of Active enrollments; NULL if course missing
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER
-- Rules   : R3
-- Author  : Senga Samuel Beni  ID: 24002
-- ============================================================================
CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
) RETURN NUMBER IS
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

    RETURN (v_max - v_active);
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END fn_seats_left;
/

-- ============================================================================
-- FUNCTION: fn_student_average
-- Purpose : Returns average of graded scores rounded to 2 decimal places; NULL if nothing graded
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER
-- Rules   : R7
-- Author  : Senga Samuel Beni  ID: 24002
-- ============================================================================
CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN students.student_id%TYPE
) RETURN NUMBER IS
    v_avg NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2)
      INTO v_avg
      FROM enrollments
     WHERE student_id = p_student_id
       AND score IS NOT NULL;

    RETURN v_avg;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END fn_student_average;
/

-- ============================================================================
-- FUNCTION: fn_can_enroll
-- Purpose : Evaluates enrollment rules in strict order:
--           1. STUDENT NOT FOUND
--           2. STUDENT NOT ACTIVE (R1)
--           3. COURSE NOT FOUND
--           4. ALREADY ENROLLED (R2)
--           5. COURSE FULL (R3, calls fn_seats_left)
--           6. GPA TOO LOW (R4)
-- Params  : p_student_id IN students.student_id%TYPE, p_course_id IN courses.course_id%TYPE
-- Returns : VARCHAR2 ('OK' or first failed rule)
-- Rules   : R1, R2, R3, R4
-- Author  : Senga Samuel Beni  ID: 24002
-- ============================================================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2 IS
    v_status      students.status%TYPE;
    v_gpa         students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_count       NUMBER;
    v_seats       NUMBER;
BEGIN
    -- 1 & 2: Check Student Existence & Active Status (R1)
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

    -- 3: Check Course Existence
    BEGIN
        SELECT course_code
          INTO v_course_code
          FROM courses
         WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- 4: Check Duplicate Enrollment (R2)
    SELECT COUNT(*)
      INTO v_count
      FROM enrollments
     WHERE student_id = p_student_id
       AND course_id  = p_course_id;

    IF v_count > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- 5: Check Course Capacity using fn_seats_left (R3)
    v_seats := fn_seats_left(p_course_id);
    IF v_seats <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- 6: Check GPA for 500-level courses (R4)
    IF REGEXP_LIKE(v_course_code, '5[0-9]{2}') AND NVL(v_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END fn_can_enroll;
/

-- ----------------------------------------------------------------------------
-- Verification SELECT Statement (Calls each of the 5 functions at least once)
-- ----------------------------------------------------------------------------
SELECT 
    c.course_code,
    c.course_id,
    fn_seats_left(c.course_id) AS seats_left,
    fn_student_name(1001) AS sample_student,
    fn_student_average(1001) AS sample_avg,
    fn_letter_grade(fn_student_average(1001)) AS avg_letter_grade,
    fn_can_enroll(1001, c.course_id) AS enrollment_check
FROM courses c
WHERE ROWNUM <= 5;