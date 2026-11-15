-- ============================================================
-- Assignment 4 (Project): The AUCA Registrar Module
-- Script  : 02_functions.sql   (Phase 1 - helper functions)
-- Course  : INSY 8311 - Database Development with PL/SQL
-- Author  : Samuella | ID: 28288
-- Run as  : lecturer user in XEPDB1 (after 01_setup_and_baseline.sql)
-- ============================================================

SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6, R9
-- Author  : Samuella | ID: 28288
-- ===========================================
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

-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : returns the first and last name of a student
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 ('First Last'), or 'Unknown student'
--           when the student ID does not exist
-- Rules   : R9
-- Author  : Samuella | ID: 28288
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_name (
  p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2
IS
  v_first_name students.first_name%TYPE;
  v_last_name  students.last_name%TYPE;
BEGIN
  SELECT first_name, last_name
  INTO   v_first_name, v_last_name
  FROM   students
  WHERE  student_id = p_student_id;

  RETURN v_first_name || ' ' || v_last_name;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RETURN 'Unknown student';
END fn_student_name;
/

-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : seats still free in a course
--           
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER, or NULL when the course does not exist
-- Rules   : R3, R9
-- Author  : Samuella | ID: 28288
-- ===========================================
CREATE OR REPLACE FUNCTION fn_seats_left (
  p_course_id IN courses.course_id%TYPE
) RETURN NUMBER
IS
  v_max_students courses.max_students%TYPE;
  v_taken        NUMBER;
BEGIN
  SELECT max_students
  INTO   v_max_students
  FROM   courses
  WHERE  course_id = p_course_id;

  SELECT COUNT(*)
  INTO   v_taken
  FROM   enrollments
  WHERE  course_id = p_course_id
  AND    status    = 'Active';

  RETURN v_max_students - v_taken;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RETURN NULL;
END fn_seats_left;
/

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : average of the graded scores of a student
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER rounded to 2 decimal places,
--           or NULL when nothing is graded
-- Rules   : R7 (the average part), R9
-- Author  : Samuella | ID: 28288
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_average (
  p_student_id IN students.student_id%TYPE
) RETURN NUMBER
IS
  v_average NUMBER;
BEGIN
  -- AVG over zero rows returns NULL 
  SELECT ROUND(AVG(score), 2)
  INTO   v_average
  FROM   enrollments
  WHERE  student_id = p_student_id
  AND    score IS NOT NULL;

  RETURN v_average;
END fn_student_average;
/

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : checks whether a student may enroll in a course
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2: 'OK', or the first rule that fails, in this order:
--           'STUDENT NOT FOUND', 'STUDENT NOT ACTIVE', 'COURSE NOT FOUND',
--           'ALREADY ENROLLED', 'COURSE FULL', 'GPA TOO LOW'
-- Rules   : R1, R2, R3, R4, R9
-- Author  : Samuella | ID: 28288
-- ===========================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
  p_student_id IN students.student_id%TYPE,
  p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2
IS
  c_advanced_level CONSTANT VARCHAR2(1) := '5';   
  c_advanced_gpa   CONSTANT NUMBER      := 3.0;   
  v_status     students.status%TYPE;
  v_gpa        students.gpa%TYPE;
  v_code       courses.course_code%TYPE;
  v_existing   NUMBER;
  v_seats_left NUMBER;
  v_level      VARCHAR2(1);
BEGIN
  -- 1. student exists?
  BEGIN
    SELECT status, gpa
    INTO   v_status, v_gpa
    FROM   students
    WHERE  student_id = p_student_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'STUDENT NOT FOUND';
  END;

  -- 2. R1: student must be Active
  IF v_status IS NULL OR v_status <> 'Active' THEN
    RETURN 'STUDENT NOT ACTIVE';
  END IF;

  -- 3. course exists?
  BEGIN
    SELECT course_code
    INTO   v_code
    FROM   courses
    WHERE  course_id = p_course_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'COURSE NOT FOUND';
  END;

  -- 4. R2: not enrolled twice 
  SELECT COUNT(*)
  INTO   v_existing
  FROM   enrollments
  WHERE  student_id = p_student_id
  AND    course_id  = p_course_id;

  IF v_existing > 0 THEN
    RETURN 'ALREADY ENROLLED';
  END IF;

  -- 5. R3: a seat must be left
  v_seats_left := fn_seats_left(p_course_id);
  IF v_seats_left <= 0 THEN
    RETURN 'COURSE FULL';
  END IF;

  -- 6. R4: first digit of the number in the course code 
  v_level := SUBSTR(REGEXP_SUBSTR(v_code, '[0-9]+'), 1, 1);
  IF v_level = c_advanced_level AND NVL(v_gpa, 0) < c_advanced_gpa THEN
    RETURN 'GPA TOO LOW';
  END IF;

  RETURN 'OK';
END fn_can_enroll;
/

-- ------------------------------------------------------------
-- Proof that every function works inside SQL 
-- ------------------------------------------------------------

-- fn_seats_left
SELECT course_code,
       course_name,
       max_students,
       fn_seats_left(course_id) AS seats_left
FROM   courses
ORDER  BY course_code;

-- fn_letter_grade this wull compare with the grade stored in the table; NULL score gives NULL
SELECT enrollment_id,
       score,
       grade                  AS stored_grade,
       fn_letter_grade(score) AS r6_grade
FROM   enrollments
WHERE  enrollment_id <= 10
ORDER  BY enrollment_id;

-- fn_student_name so the last row shows the 'Unknown student' case
SELECT student_id,
       fn_student_name(student_id) AS student_name
FROM   students
WHERE  student_id IN (1001, 1002, 1003)
UNION ALL
SELECT 9999,
       fn_student_name(9999)
FROM   dual;

-- fn_student_average
SELECT student_id,
       fn_student_name(student_id)    AS student_name,
       gpa                            AS stored_gpa,
       fn_student_average(student_id) AS average_score
FROM   students
WHERE  student_id BETWEEN 1001 AND 1010
ORDER  BY student_id;

-- fn_can_enroll: OK, ALREADY ENROLLED, GPA TOO LOW, STUDENT NOT FOUND, COURSE NOT FOUND.
-- STUDENT NOT ACTIVE and COURSE FULL need changed data, so they are proven in
-- Phase 4 .
SELECT student_id, course_code, result
FROM  (SELECT s.student_id,
              c.course_code,
              fn_can_enroll(s.student_id, c.course_id) AS result
       FROM   students s
              CROSS JOIN courses c
       WHERE  s.student_id IN (1001, 1016)
       AND    c.course_id  IN (101, 110, 111)
       UNION ALL
       SELECT 9999, 'CS101', fn_can_enroll(9999, 101) FROM dual
       UNION ALL
       SELECT 1030, '(999)', fn_can_enroll(1030, 999) FROM dual)
ORDER  BY student_id, course_code;
