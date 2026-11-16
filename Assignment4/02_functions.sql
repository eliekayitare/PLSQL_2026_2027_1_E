-- Author: Ngarambe Owen Bruno | ID: 28038
-- Module 1 | HELPER FUNCTIONS

SET SERVEROUTPUT ON SIZE UNLIMITED;

-- FUNCTION: fn_letter_grade
-- converts a score to a letter grade
-- Params  = p_score IN NUMBER
-- Returns = VARCHAR2 (A-F), or NULL when score is NULL
-- Rules   = R6
CREATE OR REPLACE FUNCTION fn_letter_grade(
  p_score IN NUMBER
) RETURN VARCHAR2
IS
BEGIN
  IF p_score IS NULL THEN
    RETURN NULL;
  ELSIF p_score < 60 THEN
    RETURN 'F';
  ELSIF p_score < 70 THEN
    RETURN 'D';
  ELSIF p_score < 80 THEN
    RETURN 'C';
  ELSIF p_score < 90 THEN
    RETURN 'B';
  END IF;
  RETURN 'A';
END;
/

-- FUNCTION: fn_student_name
-- returns the full name of a student
-- Params  = p_student_id IN students.student_id%TYPE
-- Returns = VARCHAR2 full name, or Unknown student
-- Rules   = none
CREATE OR REPLACE FUNCTION fn_student_name(
  p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2
IS
  l_full_name VARCHAR2(101);
BEGIN
  SELECT first_name || ' ' || last_name
   INTO l_full_name
   FROM students
   WHERE student_id = p_student_id;

  RETURN l_full_name;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RETURN 'Unknown student';
END;
/

-- FUNCTION: fn_seats_left
-- calculates the remaining seats in a course
-- Params  = p_course_id IN courses.course_id%TYPE
-- Returns = NUMBER seats left, or NULL when course is missing
-- Rules   = R3
CREATE OR REPLACE FUNCTION fn_seats_left(
  p_course_id IN courses.course_id%TYPE
) RETURN NUMBER
IS
  l_max_students courses.max_students%TYPE;
  l_active_count NUMBER;
BEGIN
  SELECT max_students
   INTO l_max_students
   FROM courses
   WHERE course_id = p_course_id;

  SELECT COUNT(*)
   INTO l_active_count
   FROM enrollments
   WHERE course_id = p_course_id
    AND status = 'Active';

  RETURN l_max_students - l_active_count;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RETURN NULL;
END;
/

-- FUNCTION: fn_student_average
-- calculates a student's average graded score
-- Params  = p_student_id IN students.student_id%TYPE
-- Returns = NUMBER average rounded to 2 decimals, or NULL
-- Rules   = R7
CREATE OR REPLACE FUNCTION fn_student_average(
  p_student_id IN students.student_id%TYPE
) RETURN NUMBER
IS
  l_mean_score NUMBER;
BEGIN
  SELECT AVG(score)
   INTO l_mean_score
   FROM enrollments
   WHERE student_id = p_student_id;

  RETURN ROUND(l_mean_score, 2);
END;
/

-- FUNCTION: fn_can_enroll
-- checks whether a student may enroll in a course
-- Params  = p_student_id IN students.student_id%TYPE,
--           p_course_id IN courses.course_id%TYPE
-- Returns = VARCHAR2 status or first failed rule
-- Rules   = R1, R2, R3, R4
CREATE OR REPLACE FUNCTION fn_can_enroll(
  p_student_id IN students.student_id%TYPE,
  p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2
IS
  l_status      students.status%TYPE;
  l_gpa         students.gpa%TYPE;
  l_course_code courses.course_code%TYPE;
  l_existing_enrollments       NUMBER;
  l_course_digits VARCHAR2(20);
BEGIN
  BEGIN
    SELECT status, gpa
     INTO l_status, l_gpa
     FROM students
     WHERE student_id = p_student_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'STUDENT NOT FOUND';
  END;

  IF l_status <> 'Active' THEN
    RETURN 'STUDENT NOT ACTIVE';
  END IF;

  BEGIN
    SELECT course_code
     INTO l_course_code
     FROM courses
     WHERE course_id = p_course_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'COURSE NOT FOUND';
  END;

  SELECT COUNT(*)
   INTO l_existing_enrollments
   FROM enrollments
   WHERE student_id = p_student_id
    AND course_id = p_course_id;

  IF l_existing_enrollments > 0 THEN
    RETURN 'ALREADY ENROLLED';
  END IF;

  IF fn_seats_left(p_course_id) <= 0 THEN
    RETURN 'COURSE FULL';
  END IF;

  l_course_digits := REGEXP_SUBSTR(l_course_code, '[0-9]+');
  IF SUBSTR(l_course_digits, 1, 1) = '5' AND NVL(l_gpa, 0) < 3.0 THEN
    RETURN 'GPA TOO LOW';
  END IF;

  RETURN 'OK';
END;
/

-- Function tests using real rows.
SELECT 87.3 AS score, fn_letter_grade(87.3) AS letter_grade FROM dual;

SELECT student_id, fn_student_name(student_id) AS student_name
FROM students
WHERE student_id = 1001;

SELECT course_code, fn_seats_left(course_id) AS seats_left
FROM courses
WHERE course_code = 'CS101';

SELECT student_id, fn_student_average(student_id) AS average_score
FROM students
WHERE student_id = 1001;

SELECT fn_can_enroll(1010,
    (SELECT course_id FROM courses WHERE course_code = 'CS202')) AS can_enroll
FROM dual;


