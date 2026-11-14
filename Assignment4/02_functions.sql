-- =====================================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 4: The AUCA Registrar Module
-- Phase 1: Helper Functions
-- Student: Jarwin Monboe (26233)
-- Branch: 26233_jarwin_monboe_assignment4
-- =====================================================================


-- =====================================================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : Jarwin Monboe | ID: 26233
-- =====================================================================

CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER
)
RETURN VARCHAR2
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

-- =====================================================================
-- FUNCTION: fn_student_name
-- Purpose : returns a student's first and last name
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 ('Unknown student' when the ID does not exist)
-- Rules   : none
-- Author  : Jarwin Monboe | ID: 26233
-- =====================================================================

CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
)
RETURN VARCHAR2
IS
    v_full_name VARCHAR2(200);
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

-- =====================================================================
-- FUNCTION: fn_seats_left
-- Purpose : max_students minus the number of Active enrollments
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER (NULL when the course does not exist)
-- Rules   : R3
-- Author  : Jarwin Monboe | ID: 26233
-- =====================================================================

CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
)
RETURN NUMBER
IS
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
END fn_seats_left;
/

-- =====================================================================
-- FUNCTION: fn_student_average
-- Purpose : average of a student's graded scores, 2 decimal places
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER (NULL when nothing is graded)
-- Rules   : R7
-- Author  : Jarwin Monboe | ID: 26233
-- =====================================================================

CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN students.student_id%TYPE
)
RETURN NUMBER
IS
    v_average NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2)
    INTO v_average
    FROM enrollments
    WHERE student_id = p_student_id
    AND score IS NOT NULL;

    RETURN v_average;
END fn_student_average;
/

-- =====================================================================
-- FUNCTION: fn_can_enroll
-- Purpose : checks whether a student may enroll in a course
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2 - 'OK', or the first failing rule in this order:
--           STUDENT NOT FOUND, STUDENT NOT ACTIVE, COURSE NOT FOUND,
--           ALREADY ENROLLED, COURSE FULL, GPA TOO LOW
-- Rules   : R1, R2, R3, R4
-- Author  : Jarwin Monboe | ID: 26233
-- =====================================================================

CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE
)
RETURN VARCHAR2
IS
    v_status students.status%TYPE;
    v_course_code courses.course_code%TYPE;
    v_gpa students.gpa%TYPE;
    v_course_level VARCHAR2(10);
    v_dup NUMBER;
BEGIN
    -- Check whether student exists and get status and GPA.
    BEGIN
        SELECT status, gpa
        INTO v_status, v_gpa
        FROM students
        WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    -- Rule R1: Only active students may enroll.
    IF NVL(v_status, 'x') <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- Check whether course exists.
    BEGIN
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- Rule R2: Prevent duplicate enrollment in the same course.
    SELECT COUNT(*)
    INTO v_dup
    FROM enrollments
    WHERE student_id = p_student_id
    AND course_id = p_course_id;

    IF v_dup > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- Rule R3: Check available seats using fn_seats_left.
    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- Rule R4: 500-level courses (first digit of the course number is 5)
    -- require GPA >= 3.0.
    v_course_level :=
        SUBSTR(REGEXP_SUBSTR(v_course_code, '[0-9]+'), 1, 1);

    IF v_course_level = '5' AND NVL(v_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END fn_can_enroll;
/

-- =====================================================================
-- TEST THE FIVE FUNCTIONS
-- =====================================================================

-- Test 1: Letter grade
SELECT score, fn_letter_grade(score) AS letter_grade
FROM enrollments
WHERE score IS NOT NULL;

-- Test 2: Student name
SELECT fn_student_name(1001) AS student_name
FROM dual;

-- Test 3: Available seats
SELECT course_code, fn_seats_left(course_id) AS seats_left
FROM courses;

-- Test 4: Student average
SELECT student_id,
       fn_student_average(student_id) AS average_score
FROM students;

-- Test 5: Enrollment eligibility
SELECT fn_can_enroll(1010, 103) AS eligibility
FROM dual;