-- =====================================================
-- AUCA REGISTRAR MODULE - ASSIGNMENT 4
-- Student Name: Emerance Himbazwe
-- Student ID: 28769
-- Phase 1: Helper Functions
-- =====================================================


-- =========================================================
-- FUNCTION: FN_LETTER_GRADE
-- Purpose: Returns the letter grade for a given score.
-- Parameters:
--   p_score IN NUMBER - Score to evaluate.
-- Returns: VARCHAR2 - A, B, C, D, F, or NULL.
-- Business Rule: R6 (Grade classification).
-- =========================================================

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


-- =========================================================
-- FUNCTION: FN_STUDENT_NAME
-- Purpose: Returns the full name of a student.
-- Parameters:
--   p_student_id IN students.student_id%TYPE - Student ID.
-- Returns: VARCHAR2 - Student's full name or 'Unknown student'.
-- Business Rules: No specific R1-R9 business rule applies.
-- =========================================================
CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
)
RETURN VARCHAR2
IS
    v_full_name VARCHAR2(101);
BEGIN
    SELECT first_name || ' ' || last_name
    INTO v_full_name
    FROM students
    WHERE student_id = p_student_id;

    RETURN v_full_name;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END;
/


-- =========================================================
-- FUNCTION: FN_SEATS_LEFT
-- Purpose: Calculates the remaining seats in a course.
-- Parameters:
--   p_course_id IN courses.course_id%TYPE - Course ID.
-- Returns: NUMBER - Remaining seats, or NULL if course is missing.
-- Business Rule: R3 (Active enrollments cannot exceed course capacity).
-- =========================================================

CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
)
RETURN NUMBER
IS
    v_max_students courses.max_students%TYPE;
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


-- =========================================================
-- FUNCTION: FN_STUDENT_AVERAGE
-- Purpose: Calculates the average of a student's graded scores.
-- Parameters:
--   p_student_id IN students.student_id%TYPE - Student ID.
-- Returns: NUMBER - Average score rounded to two decimal places,
--          or NULL when no graded courses exist.
-- Business Rule: R7 (GPA calculation uses graded scores).
-- =========================================================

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


-- =========================================================
-- FUNCTION: FN_CAN_ENROLL
-- Purpose: Checks whether a student is eligible to enroll.
-- Parameters:
--   p_student_id IN students.student_id%TYPE - Student ID.
--   p_course_id IN courses.course_id%TYPE - Course ID.
-- Returns: VARCHAR2 - 'OK' or the first failed rule.
-- Business Rules:
--   R1 - Student must be Active.
--   R2 - No duplicate student-course enrollment.
--   R3 - Course must have available seats.
--   R4 - 500-level courses require GPA >= 3.0.
-- =========================================================

CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE
)
RETURN VARCHAR2
IS
    v_status students.status%TYPE;
    v_gpa students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_existing NUMBER;
    v_seats NUMBER;
BEGIN
    -- Check whether student exists
    BEGIN
        SELECT status, gpa
        INTO v_status, v_gpa
        FROM students
        WHERE student_id = p_student_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    -- Check student status (R1)
    IF v_status IS NULL OR v_status <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- Check whether course exists
    BEGIN
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- Check duplicate enrollment (R2)
    SELECT COUNT(*)
    INTO v_existing
    FROM enrollments
    WHERE student_id = p_student_id
      AND course_id = p_course_id;

    IF v_existing > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- Check available seats (R3)
    v_seats := fn_seats_left(p_course_id);

    IF v_seats <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- Check 500-level course GPA requirement (R4)
    IF REGEXP_SUBSTR(v_course_code, '[0-9]') = '5'
       AND NVL(v_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END;
/

-- ===========================================
-- COMBINED FUNCTION TEST
-- Calls all five functions using real database rows
-- ===========================================

SELECT
    fn_letter_grade(e.score) AS letter_grade,
    fn_student_name(s.student_id) AS student_name,
    fn_seats_left(c.course_id) AS seats_left,
    fn_student_average(s.student_id) AS student_average,
    fn_can_enroll(s.student_id, c.course_id) AS enrollment_status
FROM enrollments e
JOIN students s
    ON s.student_id = e.student_id
JOIN courses c
    ON c.course_id = e.course_id
WHERE e.score IS NOT NULL
  AND ROWNUM = 1;