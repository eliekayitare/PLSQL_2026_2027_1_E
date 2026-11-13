
-- INSY 8311
-- ASSIGNMENT 4
-- PHASE 1: FUNCTIONS
-- Author: ISHIMWE Vanessa
-- Student ID: 27968

SET SERVEROUTPUT ON;

-- 1. FUNCTION: fn_letter_grade
-- Converts a score into a letter grade.

CREATE OR REPLACE FUNCTION fn_letter_grade(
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

-- 2. FUNCTION: fn_student_name
-- Returns the full name of a student.

CREATE OR REPLACE FUNCTION fn_student_name(
    p_student_id IN students.student_id%TYPE
)
RETURN VARCHAR2
IS
    v_name VARCHAR2(150);
BEGIN
    SELECT first_name || ' ' || last_name
    INTO v_name
    FROM students
    WHERE student_id = p_student_id;

    RETURN v_name;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END;
/

-- 3. FUNCTION: fn_seats_left
-- Calculates the remaining seats in a course.

CREATE OR REPLACE FUNCTION fn_seats_left(
    p_course_id IN courses.course_id%TYPE
)
RETURN NUMBER
IS
    v_max_students courses.max_students%TYPE;
    v_active NUMBER;
BEGIN
    SELECT max_students
    INTO v_max_students
    FROM courses
    WHERE course_id = p_course_id;

    SELECT COUNT(*)
    INTO v_active
    FROM enrollments
    WHERE course_id = p_course_id
      AND status = 'Active';

    RETURN v_max_students - v_active;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END;
/

-- 4. FUNCTION: fn_student_average
-- Calculates the average score of a student.

CREATE OR REPLACE FUNCTION fn_student_average(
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

-- 5. FUNCTION: fn_can_enroll
-- Checks whether a student can enroll in a course.

CREATE OR REPLACE FUNCTION fn_can_enroll(
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE
)
RETURN VARCHAR2
IS
    v_status students.status%TYPE;
    v_course_code courses.course_code%TYPE;
    v_gpa students.gpa%TYPE;
BEGIN
    -- Check whether student exists.
    BEGIN
        SELECT status, gpa
        INTO v_status, v_gpa
        FROM students
        WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    -- Check student status.
    IF v_status <> 'Active' THEN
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

    -- Check duplicate enrollment.
    DECLARE
        v_count NUMBER;
    BEGIN
        SELECT COUNT(*)
        INTO v_count
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id = p_course_id;

        IF v_count > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;
    END;

    -- Check course capacity.
    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- Check GPA for 500-level courses.
    IF SUBSTR(v_course_code, 3, 1) = '5'
       AND NVL(v_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END;
/

-- 6. TEST ALL FUNCTIONS

SELECT fn_letter_grade(95) AS grade_a,
       fn_letter_grade(85) AS grade_b,
       fn_letter_grade(75) AS grade_c,
       fn_letter_grade(65) AS grade_d,
       fn_letter_grade(40) AS grade_f
FROM dual;

SELECT fn_student_name(1001) AS student_name
FROM dual;

SELECT fn_student_name(9999) AS unknown_student
FROM dual;

SELECT fn_seats_left(101) AS seats_available
FROM dual;

SELECT fn_seats_left(999) AS missing_course
FROM dual;

SELECT fn_student_average(1001) AS student_average
FROM dual;

SELECT fn_can_enroll(1001, 101) AS enrollment_check
FROM dual;

SELECT fn_can_enroll(9999, 101) AS missing_student
FROM dual;

-- 7. CHECK FUNCTION COMPILATION

SELECT object_name, status
FROM user_objects
WHERE object_type = 'FUNCTION'
  AND object_name IN (
      'FN_LETTER_GRADE',
      'FN_STUDENT_NAME',
      'FN_SEATS_LEFT',
      'FN_STUDENT_AVERAGE',
      'FN_CAN_ENROLL'
  )
ORDER BY object_name;

PROMPT PHASE 1 COMPLETED.
