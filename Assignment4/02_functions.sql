-- ============================================================
-- Assignment 4: The AUCA Registrar Module
-- Phase 1: Helper Functions
-- Author : Hornella Murerwa | ID: 28229
-- Branch : 28229_hornella_murerwa_assignment4
-- Database: XEPDB1, lecturer user
-- Run with: Run Script (F5) in SQL Developer, after 01_setup_and_baseline.sql
-- None of these functions change data, so all of them can be
-- called from SQL statements (R9: no COMMIT / ROLLBACK).
-- ============================================================


-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params  : p_score IN enrollments.score%TYPE
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : Hornella Murerwa | ID: 28229
-- ===========================================
CREATE OR REPLACE FUNCTION fn_letter_grade (
  p_score IN enrollments.score%TYPE
) RETURN VARCHAR2
IS
BEGIN
  -- CASE is checked top to bottom, so each WHEN only needs its lower bound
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
-- Returns : VARCHAR2 ('First Last'), or 'Unknown student'
--           when the ID does not exist
-- Rules   : none (helper used by pr_enroll_student, R8 messages)
-- Author  : Hornella Murerwa | ID: 28229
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
  WHEN NO_DATA_FOUND THEN
    RETURN 'Unknown student';
END fn_student_name;
/


-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : returns how many seats remain in a course
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER (max_students minus Active enrollments),
--           or NULL if the course does not exist
-- Rules   : R3
-- Author  : Hornella Murerwa | ID: 28229
-- ===========================================
CREATE OR REPLACE FUNCTION fn_seats_left (
  p_course_id IN courses.course_id%TYPE
) RETURN NUMBER
IS
  v_max    courses.max_students%TYPE;
  v_active NUMBER;
BEGIN
  -- Raises NO_DATA_FOUND when the course does not exist
  SELECT max_students
    INTO v_max
    FROM courses
   WHERE course_id = p_course_id;

  -- Only Active enrollments use up a seat
  SELECT COUNT(*)
    INTO v_active
    FROM enrollments
   WHERE course_id = p_course_id
     AND status    = 'Active';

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
-- Returns : NUMBER rounded to 2 decimals,
--           or NULL if the student has no graded course
-- Rules   : R7 (used by pr_recalculate_gpa)
-- Author  : Hornella Murerwa | ID: 28229
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_average (
  p_student_id IN students.student_id%TYPE
) RETURN NUMBER
IS
  v_avg NUMBER;
BEGIN
  -- AVG ignores NULL scores and returns NULL (not an error)
  -- when there are no graded rows at all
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
-- Purpose : checks whether a student may enroll in a course
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2 - 'OK', or the first rule that fails, in order:
--           'STUDENT NOT FOUND', 'STUDENT NOT ACTIVE', 'COURSE NOT FOUND',
--           'ALREADY ENROLLED', 'COURSE FULL', 'GPA TOO LOW'
-- Rules   : R1, R2, R3, R4
-- Author  : Hornella Murerwa | ID: 28229
-- ===========================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
  p_student_id IN students.student_id%TYPE,
  p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2
IS
  c_min_gpa_500 CONSTANT NUMBER := 3.0;   -- R4: minimum GPA for 500-level courses

  v_status students.status%TYPE;
  v_gpa    students.gpa%TYPE;
  v_code   courses.course_code%TYPE;
  v_count  NUMBER;
BEGIN
  -- Check 1: does the student exist?
  BEGIN
    SELECT status, gpa
      INTO v_status, v_gpa
      FROM students
     WHERE student_id = p_student_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'STUDENT NOT FOUND';
  END;

  -- Check 2 (R1): only Active students may enroll
  IF v_status IS NULL OR v_status <> 'Active' THEN
    RETURN 'STUDENT NOT ACTIVE';
  END IF;

  -- Check 3: does the course exist?
  BEGIN
    SELECT course_code
      INTO v_code
      FROM courses
     WHERE course_id = p_course_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'COURSE NOT FOUND';
  END;

  -- Check 4 (R2): any existing row counts, whatever its status, because
  -- ENROLLMENTS has a UNIQUE (student_id, course_id) constraint
  SELECT COUNT(*)
    INTO v_count
    FROM enrollments
   WHERE student_id = p_student_id
     AND course_id  = p_course_id;

  IF v_count > 0 THEN
    RETURN 'ALREADY ENROLLED';
  END IF;

  -- Check 5 (R3): reuse fn_seats_left instead of repeating its logic
  IF fn_seats_left(p_course_id) <= 0 THEN
    RETURN 'COURSE FULL';
  END IF;

  -- Check 6 (R4): the first digit of the number in the course code is
  -- the level, e.g. CS501 -> 501 -> '5'. Those need a GPA of at least 3.0.
  IF SUBSTR(REGEXP_SUBSTR(v_code, '[0-9]+'), 1, 1) = '5'
     AND NVL(v_gpa, 0) < c_min_gpa_500 THEN
    RETURN 'GPA TOO LOW';
  END IF;

  RETURN 'OK';
END fn_can_enroll;
/


-- ============ Proof: every function called inside a SELECT ============
-- All five functions are called on real rows. Students 1001, 1010 and
-- 1016 are checked against CS501, a 500-level course.
SELECT s.student_id,
       fn_student_name(s.student_id)                      AS student_name,
       fn_student_average(s.student_id)                   AS avg_score,
       fn_letter_grade(fn_student_average(s.student_id))  AS avg_letter,
       fn_seats_left(c.course_id)                         AS seats_left_cs501,
       fn_can_enroll(s.student_id, c.course_id)           AS can_enroll_cs501
FROM students s
CROSS JOIN courses c
WHERE c.course_code = 'CS501'
  AND s.student_id IN (1001, 1010, 1016)
ORDER BY s.student_id;
