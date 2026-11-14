-- =====================================================================

-- 02_functions.sql  |  
--INSY 8311 - Assignment 4 - Phase 1
-- Author : SINGIZWA Benitha | ID: 27908
-- Five helper functions. None of them changes data (callable from SQL).
-- =====================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200

-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : [Your Name] | ID: [Your ID]
-- ===========================================
CREATE OR REPLACE FUNCTION fn_letter_grade (
  p_score IN NUMBER
) RETURN VARCHAR2
IS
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

-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : returns a student's first and last name
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 ('First Last'), or 'Unknown student' if the ID
--           does not exist
-- Rules   : (none - helper used by R8 messages)
-- Author  : [Your Name] | ID: [Your ID]
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_name (
  p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2
IS
  v_name VARCHAR2(200);
BEGIN
  SELECT first_name || ' ' || last_name
  INTO   v_name
  FROM   students
  WHERE  student_id = p_student_id;
  RETURN v_name;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RETURN 'Unknown student';
END fn_student_name;
/

-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : seats still available in a course
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER = max_students - number of Active enrollments,
--           or NULL if the course does not exist
-- Rules   : R3
-- Author  : [Your Name] | ID: [Your ID]
-- ===========================================
CREATE OR REPLACE FUNCTION fn_seats_left (
  p_course_id IN courses.course_id%TYPE
) RETURN NUMBER
IS
  v_max    courses.max_students%TYPE;
  v_active NUMBER;
BEGIN
  SELECT max_students
  INTO   v_max
  FROM   courses
  WHERE  course_id = p_course_id;

  SELECT COUNT(*)
  INTO   v_active
  FROM   enrollments
  WHERE  course_id = p_course_id
  AND    status    = 'Active';

  RETURN v_max - v_active;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RETURN NULL;
END fn_seats_left;
/

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : average of a student's graded scores
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER rounded to 2 decimals, or NULL if nothing is graded
-- Rules   : R7 (input of the GPA formula)
-- Author  : [Your Name] | ID: [Your ID]
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_average (
  p_student_id IN students.student_id%TYPE
) RETURN NUMBER
IS
  v_avg NUMBER;
BEGIN
  -- AVG ignores NULL scores and returns NULL when no row is graded
  SELECT ROUND(AVG(score), 2)
  INTO   v_avg
  FROM   enrollments
  WHERE  student_id = p_student_id
  AND    score IS NOT NULL;
  RETURN v_avg;
END fn_student_average;
/

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : checks every enrollment rule and reports the first failure
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2: 'OK' or the first failing check, in this order:
--           'STUDENT NOT FOUND', 'STUDENT NOT ACTIVE', 'COURSE NOT FOUND',
--           'ALREADY ENROLLED', 'COURSE FULL', 'GPA TOO LOW'
-- Rules   : R1, R2, R3 (via fn_seats_left), R4
-- Author  : [Your Name] | ID: [Your ID]
-- ===========================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
  p_student_id IN students.student_id%TYPE,
  p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2
IS
  v_status  students.status%TYPE;
  v_gpa     students.gpa%TYPE;
  v_code    courses.course_code%TYPE;
  v_exists  NUMBER;
  v_seats   NUMBER;
BEGIN
  -- student must exist
  BEGIN
    SELECT status, gpa
    INTO   v_status, v_gpa
    FROM   students
    WHERE  student_id = p_student_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'STUDENT NOT FOUND';
  END;

  -- R1
  IF v_status <> 'Active' THEN
    RETURN 'STUDENT NOT ACTIVE';
  END IF;

  -- course must exist
  BEGIN
    SELECT course_code
    INTO   v_code
    FROM   courses
    WHERE  course_id = p_course_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'COURSE NOT FOUND';
  END;

  -- R2
  SELECT COUNT(*)
  INTO   v_exists
  FROM   enrollments
  WHERE  student_id = p_student_id
  AND    course_id  = p_course_id;
  IF v_exists > 0 THEN
    RETURN 'ALREADY ENROLLED';
  END IF;

  -- R3 (reuse fn_seats_left)
  v_seats := fn_seats_left(p_course_id);
  IF v_seats <= 0 THEN
    RETURN 'COURSE FULL';
  END IF;

  -- R4: first digit of the course number is 5 (e.g. CS501)
  IF REGEXP_SUBSTR(v_code, '[0-9]') = '5' AND NVL(v_gpa, 0) < 3.0 THEN
    RETURN 'GPA TOO LOW';
  END IF;

  RETURN 'OK';
END fn_can_enroll;
/

SHOW ERRORS

-- ---------------------------------------------------------------------
-- Proof that the functions work inside SQL (real rows)
-- ---------------------------------------------------------------------
SELECT course_code, course_name, fn_seats_left(course_id) AS seats_left
FROM   courses
ORDER  BY course_code;

SELECT student_id,
       fn_student_name(student_id)    AS student_name,
       gpa                            AS stored_gpa,
       fn_student_average(student_id) AS average_score
FROM   students
ORDER  BY student_id;

SELECT enrollment_id, score, fn_letter_grade(score) AS letter_grade
FROM   enrollments
WHERE  score IS NOT NULL
ORDER  BY enrollment_id;

-- fn_can_enroll on real rows, plus one unknown student and one unknown course
SELECT s.student_id, c.course_id, c.course_code,
       fn_can_enroll(s.student_id, c.course_id) AS can_enroll
FROM   students s CROSS JOIN courses c
WHERE  s.student_id IN (1001, 1010, 1016)
AND    c.course_id  IN (101, 103, 110)
UNION ALL
SELECT 9999, 101, 'CS?', fn_can_enroll(9999, 101) FROM dual
UNION ALL
SELECT 1030, 999, 'XX?', fn_can_enroll(1030, 999) FROM dual;
