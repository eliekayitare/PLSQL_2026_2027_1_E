-- ===========================================================
-- Script  : 02_functions.sql   (Phase 1 - helper functions)
-- Author  : Barahira Shimwa Organ | ID: 28993
-- None of these functions changes data (usable inside SELECT).
-- ===========================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : Barahira Shimwa Organ | ID: 28993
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
-- Purpose : returns the first and last name of a student
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 ('First Last'), or 'Unknown student'
--           when the ID does not exist
-- Rules   : none (helper used by R8 messages)
-- Author  : Barahira Shimwa Organ | ID: 28993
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
-- Purpose : seats still free in a course
--           (max_students minus Active enrollments)
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER (can be 0 or negative if over-filled),
--           NULL if the course does not exist
-- Rules   : R3
-- Author  : Barahira Shimwa Organ | ID: 28993
-- ===========================================
CREATE OR REPLACE FUNCTION fn_seats_left (
  p_course_id IN courses.course_id%TYPE
) RETURN NUMBER
IS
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
--           NULL if the student has no graded enrollment
-- Rules   : R7 (input of the GPA formula)
-- Author  : Barahira Shimwa Organ | ID: 28993
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_average (
  p_student_id IN students.student_id%TYPE
) RETURN NUMBER
IS
  v_avg NUMBER;
BEGIN
  -- AVG ignores NULL scores and returns NULL when there is no graded row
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
-- Purpose : checks whether a student may enroll in a course and
--           returns the FIRST rule that fails
-- Params  : p_student_id IN students.student_id%TYPE,
--           p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2: 'OK' or one of 'STUDENT NOT FOUND',
--           'STUDENT NOT ACTIVE', 'COURSE NOT FOUND',
--           'ALREADY ENROLLED', 'COURSE FULL', 'GPA TOO LOW'
-- Rules   : R1, R2, R3, R4
-- Author  : Barahira Shimwa Organ | ID: 28993
-- ===========================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
  p_student_id IN students.student_id%TYPE,
  p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2
IS
  v_status   students.status%TYPE;
  v_gpa      students.gpa%TYPE;
  v_code     courses.course_code%TYPE;
  v_existing NUMBER;
BEGIN
  -- 1. student must exist
  BEGIN
    SELECT status, gpa INTO v_status, v_gpa
      FROM students WHERE student_id = p_student_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
  END;

  -- 2. R1: student must be Active
  IF v_status IS NULL OR v_status <> 'Active' THEN
    RETURN 'STUDENT NOT ACTIVE';
  END IF;

  -- 3. course must exist
  BEGIN
    SELECT course_code INTO v_code
      FROM courses WHERE course_id = p_course_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
  END;

  -- 4. R2: no second enrollment in the same course
  --    (any status counts: the table has UNIQUE(student_id, course_id))
  SELECT COUNT(*) INTO v_existing
    FROM enrollments
   WHERE student_id = p_student_id
     AND course_id  = p_course_id;
  IF v_existing > 0 THEN
    RETURN 'ALREADY ENROLLED';
  END IF;

  -- 5. R3: seats left (reuse fn_seats_left)
  IF fn_seats_left(p_course_id) <= 0 THEN
    RETURN 'COURSE FULL';
  END IF;

  -- 6. R4: 500-level course (first digit of the number in the code is 5)
  IF SUBSTR(REGEXP_SUBSTR(v_code, '[0-9]+'), 1, 1) = '5'
     AND NVL(v_gpa, 0) < 3.0 THEN
    RETURN 'GPA TOO LOW';
  END IF;

  RETURN 'OK';
END fn_can_enroll;
/

-- ---------- Proof that all five work inside SQL (real rows) ----------
PROMPT === Functions inside SELECT statements ===
SELECT c.course_code,
       fn_seats_left(c.course_id) AS seats_left
  FROM courses c
 ORDER BY c.course_code;

SELECT s.student_id,
       fn_student_name(s.student_id)    AS name,
       s.gpa                            AS stored_gpa,
       fn_student_average(s.student_id) AS avg_score,
       fn_letter_grade(fn_student_average(s.student_id)) AS avg_letter,
       fn_can_enroll(s.student_id, 110) AS can_enroll_110
  FROM students s
 ORDER BY s.student_id;

SELECT e.enrollment_id, e.score, e.grade AS stored_grade,
       fn_letter_grade(e.score) AS computed_grade
  FROM enrollments e
 WHERE e.score IS NOT NULL
   AND ROWNUM <= 15;

SELECT fn_student_name(99999) AS unknown_id,
       fn_seats_left(9999)    AS missing_course,
       fn_letter_grade(NULL)  AS null_score
  FROM dual;

SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_type = 'FUNCTION'
   AND object_name LIKE 'FN\_%' ESCAPE '\'
 ORDER BY object_name;
