-- ============================================================
-- AUCA REGISTRAR MODULE
-- INSY 8311 - ASSIGNMENT 4
-- Student: Umwali Keza Kenia
-- Student ID: 29079
--
-- PHASE 1 - HELPER FUNCTIONS
-- ============================================================


-- ===========================================
-- PHASE 1 - 1.1
-- FUNCTION: fn_letter_grade
-- Purpose : Converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : Umwali Keza Kenia | ID: 29079
-- ===========================================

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
END;
/

-- ===========================================
-- TEST: fn_letter_grade with existing scores
-- Purpose: Verify letter grade conversion
--          using actual enrollment scores.
-- ===========================================

SELECT
    score,
    fn_letter_grade(score) AS letter_grade
FROM enrollments
WHERE score IS NOT NULL
FETCH FIRST 10 ROWS ONLY;

-- ===========================================
-- TEST: fn_letter_grade with NULL input
-- Purpose: Verify that the function returns
--          NULL when the input score is NULL.
-- ===========================================

SELECT fn_letter_grade(NULL) AS null_test
FROM dual;

-- ===========================================
-- PHASE 1 - 1.2
-- FUNCTION: fn_student_name
-- Purpose : Returns a student's full name
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 (first and last name),
--           or 'Unknown student' if not found
-- Rules   : No data modification
-- Author  : Umwali Keza Kenia | ID: 29079
-- ===========================================

CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
)
RETURN VARCHAR2
IS
    v_student_name VARCHAR2(101);
BEGIN
    SELECT first_name || ' ' || last_name
    INTO v_student_name
    FROM students
    WHERE student_id = p_student_id;

    RETURN v_student_name;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END;
/

-- ===========================================
-- TEST: fn_student_name with existing students
-- Purpose: Verify that the function returns
--          students' first and last names.
-- ===========================================

SELECT
    student_id,
    fn_student_name(student_id) AS student_name
FROM students
FETCH FIRST 10 ROWS ONLY;

-- ===========================================
-- TEST: fn_student_name with unknown student
-- Purpose: Verify that the function returns
--          'Unknown student' for an invalid ID.
-- ===========================================

SELECT fn_student_name(999999) AS student_name
FROM dual;

-- ===========================================
--PHASE 1 - 1.3
-- FUNCTION: fn_seats_left
-- Purpose : Calculates the remaining seats in a course
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER (remaining seats), or NULL if course is missing
-- Rules   : Counts only Active enrollments
-- Author  : Umwali Keza Kenia | ID: 29079
-- ===========================================

CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
)
RETURN NUMBER
IS
    v_max_students NUMBER;
    v_active_enrollments NUMBER;
BEGIN
    SELECT max_students
    INTO v_max_students
    FROM courses
    WHERE course_id = p_course_id;

    SELECT COUNT(*)
    INTO v_active_enrollments
    FROM enrollments
    WHERE course_id = p_course_id
      AND status = 'Active';

    RETURN v_max_students - v_active_enrollments;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/

-- ===========================================
-- TEST 1: Test fn_seats_left using existing courses
-- Purpose: Display course capacity and calculate
--          the number of remaining seats.
-- Expected: Seats left = Maximum students - Active enrollments.
-- ===========================================

SELECT
    course_code,
    course_name,
    max_students,
    fn_seats_left(course_id) AS seats_left
FROM courses
FETCH FIRST 10 ROWS ONLY;


-- ===========================================
-- TEST 2: Test fn_seats_left with an invalid course ID
-- Purpose: Verify that the function returns NULL
--          when the requested course does not exist.
-- Expected: NULL (blank result).
-- ===========================================

SELECT fn_seats_left(999999) AS seats_left
FROM dual;

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : Calculates a student's average graded score
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER rounded to two decimal places,
--           or NULL if the student has no graded courses
-- Rules   : Uses only enrollments with recorded scores
-- Author  : Umwali Keza Kenia | ID: 29079
-- ===========================================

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
END;
/

-- ===========================================
-- TEST 1: Test fn_student_average for students
--          who have graded enrollments
-- Purpose: Calculate and display the average
--          score for students with recorded grades.
-- Expected: Average scores rounded to 2 decimal places.
-- ===========================================

SELECT
    student_id,
    fn_student_name(student_id) AS student_name,
    fn_student_average(student_id) AS average_score
FROM students
WHERE EXISTS (
    SELECT 1
    FROM enrollments
    WHERE enrollments.student_id = students.student_id
      AND score IS NOT NULL
)
FETCH FIRST 10 ROWS ONLY;


-- ===========================================
-- TEST 2: Test fn_student_average for students
--          without graded enrollments
-- Purpose: Verify that the function returns NULL
--          when a student has no recorded scores.
-- Expected: NULL (blank result).
-- ===========================================

SELECT
    student_id,
    fn_student_name(student_id) AS student_name,
    fn_student_average(student_id) AS average_score
FROM students
WHERE NOT EXISTS (
    SELECT 1
    FROM enrollments
    WHERE enrollments.student_id = students.student_id
      AND score IS NOT NULL
)
FETCH FIRST 10 ROWS ONLY;