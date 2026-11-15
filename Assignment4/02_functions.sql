 SET SERVEROUTPUT ON

-- PHASE 1 : Helper Functions

-- ===============================================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : Munyemana Umuhoza Delice Christella | ID: 28208
-- ===============================================================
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

-- =============================================================
-- FUNCTION: fn_student_name
-- Purpose : returns the first and last name of a student
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 (first name + last name), or
--           'Unknown student' when the ID does not exist
-- Rules   : none (helper used by reports)
-- Author  : Munyemana Umuhoza Delice Christella | ID: 28208
-- ==============================================================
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

-- ============================================================
-- FUNCTION: fn_seats_left
-- Purpose : number of free seats in a course
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER (max_students minus Active enrollments),
--           or NULL when the course does not exist
-- Rules   : R3
-- Author  : Munyemana Umuhoza Delice Christella | ID: 28208
-- ==============================================================
CREATE OR REPLACE FUNCTION fn_seats_left (
  p_course_id IN courses.course_id%TYPE
) RETURN NUMBER
IS
  c_active     CONSTANT enrollments.status%TYPE := 'Active';
  v_max        courses.max_students%TYPE;
  v_active_cnt NUMBER;
BEGIN
  SELECT max_students
  INTO   v_max
  FROM   courses
  WHERE  course_id = p_course_id;

  SELECT COUNT(*)
  INTO   v_active_cnt
  FROM   enrollments
  WHERE  course_id = p_course_id
  AND    status    = c_active;

  RETURN v_max - v_active_cnt;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RETURN NULL;
END fn_seats_left;
/

-- ============================================================
-- FUNCTION: fn_student_average
-- Purpose : average of a student's graded scores
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER (average rounded to 2 decimals),
--           or NULL when the student has no graded course
-- Rules   : R7 (the average part of the GPA formula)
-- Author  : Munyemana Umuhoza Delice Christella | ID: 28208
-- ==============================================================
CREATE OR REPLACE FUNCTION fn_student_average (
  p_student_id IN students.student_id%TYPE
) RETURN NUMBER
IS
  v_average NUMBER;
BEGIN
  -- AVG ignores NULL scores and returns NULL when nothing is graded
  SELECT ROUND(AVG(score), 2)
  INTO   v_average
  FROM   enrollments
  WHERE  student_id = p_student_id
  AND    score IS NOT NULL;

  RETURN v_average;
END fn_student_average;
/

-- ========================================================================
-- FUNCTION: fn_can_enroll
-- Purpose : checks whether a student may enroll in a course and
--           returns the first rule that fails
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2: 'OK', or the first failing check in this order:
--           'STUDENT NOT FOUND', 'STUDENT NOT ACTIVE', 'COURSE NOT FOUND',
--           'ALREADY ENROLLED', 'COURSE FULL', 'GPA TOO LOW'
-- Rules   : R1, R2, R3 (uses fn_seats_left), R4
-- Author  : Munyemana Umuhoza Delice Christella | ID: 28208
-- ==========================================================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
  p_student_id IN students.student_id%TYPE,
  p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2
IS
  c_active_status CONSTANT students.status%TYPE := 'Active';
  c_senior_level  CONSTANT VARCHAR2(1)          := '5';  
  c_min_gpa       CONSTANT students.gpa%TYPE    := 3.0;   

  v_status      students.status%TYPE;
  v_gpa         students.gpa%TYPE;
  v_course_code courses.course_code%TYPE;
  v_already     NUMBER;
  v_seats       NUMBER;
BEGIN
  -- 1. student must exist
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
  IF NVL(v_status, 'x') <> c_active_status THEN
    RETURN 'STUDENT NOT ACTIVE';
  END IF;

  -- 3. course must exist
  BEGIN
    SELECT course_code
    INTO   v_course_code
    FROM   courses
    WHERE  course_id = p_course_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'COURSE NOT FOUND';
  END;

  -- 4. R2: not already enrolled in this course
  SELECT COUNT(*)
  INTO   v_already
  FROM   enrollments
  WHERE  student_id = p_student_id
  AND    course_id  = p_course_id;

  IF v_already > 0 THEN
    RETURN 'ALREADY ENROLLED';
  END IF;

  -- 5. R3: seats must be left (reuses fn_seats_left)
  v_seats := fn_seats_left(p_course_id);
  IF v_seats <= 0 THEN
    RETURN 'COURSE FULL';
  END IF;

  -- 6. R4: 500-level courses need a GPA of at least 3.0
  
  IF REGEXP_SUBSTR(v_course_code, '[0-9]') = c_senior_level
     AND NVL(v_gpa, 0) < c_min_gpa THEN
    RETURN 'GPA TOO LOW';
  END IF;

  RETURN 'OK';
END fn_can_enroll;
/

-- =============================================================
-- Tests: each function called inside a SELECT on real rows
-- =============================================================

-- fn_letter_grade
SELECT student_id, course_id, score, fn_letter_grade(score) AS letter_grade
FROM   enrollments
ORDER  BY student_id, course_id;

-- fn_student_name (also one ID that does not exist)
SELECT student_id, fn_student_name(student_id) AS full_name
FROM   students
ORDER  BY student_id;

SELECT fn_student_name(99999) AS unknown_test FROM dual;

-- fn_seats_left (also a course that does not exist)
SELECT course_code, max_students, fn_seats_left(course_id) AS seats_left
FROM   courses
ORDER  BY course_code;

SELECT fn_seats_left(99999) AS unknown_course_test FROM dual;

-- fn_student_average
SELECT student_id, fn_student_average(student_id) AS average_score
FROM   students
ORDER  BY student_id;

-- fn_can_enroll: several students against several courses
SELECT s.student_id,
       c.course_code,
       fn_can_enroll(s.student_id, c.course_id) AS result
FROM   students s
       CROSS JOIN courses c
WHERE  c.course_code IN ('CS101', 'CS501')
ORDER  BY s.student_id, c.course_code;

-- fn_can_enroll: IDs that do not exist
SELECT fn_can_enroll(99999, 1) AS student_test FROM dual;


