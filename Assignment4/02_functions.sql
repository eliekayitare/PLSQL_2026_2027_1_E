-- ############################################################
-- INSY 8311 - Assignment 4: The AUCA Registrar Module
-- Phase 1: Helper Functions           (02_functions.sql)
-- Author : Obay Eljinaid Benoof Abbas | ID: 28801
-- Run AFTER 01_setup_and_baseline.sql
-- ############################################################

SET SERVEROUTPUT ON;

-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ===========================================
CREATE OR REPLACE FUNCTION fn_letter_grade (
    p_score IN NUMBER
) RETURN VARCHAR2 IS
BEGIN
    RETURN CASE
               WHEN p_score IS NULL THEN NULL
               WHEN p_score >= 90   THEN 'A'
               WHEN p_score >= 80   THEN 'B'
               WHEN p_score >= 70   THEN 'C'
               WHEN p_score >= 60   THEN 'D'
               ELSE 'F'
           END;
END fn_letter_grade;
/
SHOW ERRORS;


-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : returns the full name of a student
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 'First Last', or 'Unknown student'
--           when the ID does not exist
-- Rules   : none (helper, reads data only)
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2 IS
    v_name VARCHAR2(101);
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
SHOW ERRORS;


-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : free seats in a course
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER = max_students - Active enrollments,
--           or NULL when the course does not exist
-- Rules   : R3 (supplies the number the rule is checked with)
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ===========================================
CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
) RETURN NUMBER IS
    v_max_students courses.max_students%TYPE;
    v_active       NUMBER;
BEGIN
    SELECT max_students
      INTO v_max_students
      FROM courses
     WHERE course_id = p_course_id;

    SELECT COUNT(*)
      INTO v_active
      FROM enrollments
     WHERE course_id = p_course_id
       AND status    = 'Active';

    RETURN v_max_students - v_active;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END fn_seats_left;
/
SHOW ERRORS;


-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : average of a student's graded scores
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER rounded to 2 decimals, or NULL when the
--           student has no graded course (or does not exist)
-- Rules   : R7 (supplies the average the GPA is built from)
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN students.student_id%TYPE
) RETURN NUMBER IS
    v_average NUMBER;
BEGIN
    -- AVG ignores NULLs and returns NULL when there is nothing to average,
    -- so no exception handler is needed here
    SELECT ROUND(AVG(score), 2)
      INTO v_average
      FROM enrollments
     WHERE student_id = p_student_id
       AND score IS NOT NULL;

    RETURN v_average;
END fn_student_average;
/
SHOW ERRORS;


-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : decides whether a student may enroll in a course
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2 'OK', or the first rule that fails, in
--           this order: 'STUDENT NOT FOUND', 'STUDENT NOT ACTIVE',
--           'COURSE NOT FOUND', 'ALREADY ENROLLED', 'COURSE FULL',
--           'GPA TOO LOW'
-- Rules   : R1, R2, R3 (via fn_seats_left), R4
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ===========================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2 IS
    c_min_gpa_500 CONSTANT students.gpa%TYPE := 3.0;   -- R4

    v_status      students.status%TYPE;
    v_gpa         students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_existing    NUMBER;
BEGIN
    -- 1) the student must exist
    BEGIN
        SELECT status, gpa
          INTO v_status, v_gpa
          FROM students
         WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'STUDENT NOT FOUND';
    END;

    -- 2) R1: only Active students
    IF v_status IS NULL OR v_status <> 'Active' THEN
        RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- 3) the course must exist
    BEGIN
        SELECT course_code
          INTO v_course_code
          FROM courses
         WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'COURSE NOT FOUND';
    END;

    -- 4) R2: not twice in the same course
    SELECT COUNT(*)
      INTO v_existing
      FROM enrollments
     WHERE student_id = p_student_id
       AND course_id  = p_course_id;

    IF v_existing > 0 THEN
        RETURN 'ALREADY ENROLLED';
    END IF;

    -- 5) R3: there must be a free seat
    IF fn_seats_left(p_course_id) <= 0 THEN
        RETURN 'COURSE FULL';
    END IF;

    -- 6) R4: 500-level course (first digit of the number in the code is 5)
    IF SUBSTR(REGEXP_SUBSTR(v_course_code, '[0-9]+'), 1, 1) = '5'
       AND NVL(v_gpa, 0) < c_min_gpa_500 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END fn_can_enroll;
/
SHOW ERRORS;


-- ############################################################
-- TESTS  (functions only read data, nothing to roll back)
-- ############################################################

-- All five functions must be VALID
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_type = 'FUNCTION'
   AND object_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                       'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL')
 ORDER BY object_name;

-- ---------- Required: ONE SELECT that calls all five on real rows ----------
-- Course 110 is the 500-level course, so fn_can_enroll shows OK / GPA TOO LOW.
SELECT s.student_id,
       fn_student_name(s.student_id)                        AS student_name,
       s.status,
       s.gpa,
       fn_student_average(s.student_id)                     AS average_score,
       fn_letter_grade(fn_student_average(s.student_id))    AS average_letter,
       fn_seats_left(110)                                   AS seats_left_110,
       fn_can_enroll(s.student_id, 110)                     AS can_enroll_110
  FROM students s
 ORDER BY s.student_id;

-- ---------- fn_seats_left on every course (compare with Phase 0 Query 1) ----------
SELECT course_id, course_code, max_students,
       fn_seats_left(course_id) AS seats_left
  FROM courses
 ORDER BY course_id;

-- ---------- fn_letter_grade on real scores ----------
SELECT enrollment_id, student_id, course_id, score, grade AS stored_grade,
       fn_letter_grade(score) AS function_grade
  FROM enrollments
 WHERE enrollment_id <= 10
 ORDER BY enrollment_id;

-- ---------- Edge cases ----------
SELECT fn_letter_grade(NULL)      AS grade_of_null,
       fn_letter_grade(90)        AS grade_90,
       fn_letter_grade(89.5)      AS grade_89_5,
       fn_letter_grade(59.5)      AS grade_59_5,
       fn_student_name(9999)      AS unknown_student,
       fn_seats_left(999)         AS unknown_course,
       fn_student_average(9999)   AS no_scores
  FROM dual;

SELECT fn_can_enroll(9999, 101) AS no_student,
       fn_can_enroll(1001, 999) AS no_course,
       fn_can_enroll(1001, 101) AS already_enrolled,
       fn_can_enroll(1016, 110) AS gpa_too_low,
       fn_can_enroll(1010, 103) AS ok_case
  FROM dual;