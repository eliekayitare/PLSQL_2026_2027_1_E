-- ========================================================
-- PHASE 1: Helper functions (read-only, no COMMIT/ROLLBACK)
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules : R6
-- Author : [kayitesi costah] | ID: [20251SEN112]
-- =========================================================
SET SERVEROUTPUT ON;
CREATE OR REPLACE FUNCTION fn_letter_grade (
  p_score IN NUMBER) RETURN VARCHAR2 IS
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

-- ============================================================================
-- FUNCTION: fn_student_name
-- Purpose : returns first_name and last_name of a student
-- Params : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 full name, or 'Unknown student' if the ID does not exist
-- Rules : none
-- Author : [kayitesi costah] | ID: [20251SEN112]
-- ============================================================================
SET SERVEROUTPUT ON;
CREATE OR REPLACE FUNCTION fn_student_name (
  p_student_id IN students.student_id%TYPE) RETURN VARCHAR2 IS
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
END ;
/

-- ===================================================================================
-- FUNCTION: fn_seats_left
-- Purpose : seats still free in a course
-- Params : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER (max_students - Active enrollments), NULL if course does not exist
-- Rules : R3
-- Author : [kayitesi costah] | ID: [20251SEN112]
-- ====================================================================================
SET SERVEROUTPUT ON;
CREATE OR REPLACE FUNCTION fn_seats_left (
  p_course_id IN courses.course_id%TYPE) RETURN NUMBER IS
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
  AND    status = 'Active';

  RETURN v_max - v_active;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RETURN NULL;
END ;
/

-- ==================================================================
-- FUNCTION: fn_student_average
-- Purpose : average of a student's graded scores
-- Params : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER rounded to 2 decimals, NULL if nothing is graded
-- Rules : R7 (input of the GPA formula)
-- Author : [kayitesi costah] | ID: [20251SEN112]
-- ==================================================================
SET SERVEROUTPUT ON;
CREATE OR REPLACE FUNCTION fn_student_average (
  p_student_id IN students.student_id%TYPE) RETURN NUMBER IS
  v_avg NUMBER;
BEGIN
  SELECT ROUND(AVG(score), 2)
  INTO   v_avg
  FROM   enrollments
  WHERE  student_id = p_student_id
  AND    score IS NOT NULL;
  RETURN v_avg;
END ;
/

-- ========================================================================
-- FUNCTION: fn_can_enroll
-- Purpose : checks whether a student may enroll in a course
-- Params : p_student_id IN students.student_id%TYPE
--          p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2: 'OK' or the first failing check in this order:
--          'STUDENT NOT FOUND', 'STUDENT NOT ACTIVE', 'COURSE NOT FOUND',
--           'ALREADY ENROLLED', 'COURSE FULL', 'GPA TOO LOW'
-- Rules : R1, R2, R3, R4
-- Author : [kayitesi costah] | ID: [20251SEN112]
-- ========================================================================
SET SERVEROUTPUT ON;
CREATE OR REPLACE FUNCTION fn_can_enroll (
  p_student_id IN students.student_id%TYPE,
  p_course_id  IN courses.course_id%TYPE) RETURN VARCHAR2 IS
  v_status students.status%TYPE;
  v_gpa    students.gpa%TYPE;
  v_code   courses.course_code%TYPE;
  v_count  NUMBER;
BEGIN
  BEGIN
    SELECT status, gpa
    INTO   v_status, v_gpa
    FROM   students
    WHERE  student_id = p_student_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'STUDENT NOT FOUND';
  END;

  IF v_status <> 'Active' THEN
    RETURN 'STUDENT NOT ACTIVE';
  END IF;

  BEGIN
    SELECT course_code
    INTO   v_code
    FROM   courses
    WHERE  course_id = p_course_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'COURSE NOT FOUND';
  END;

  SELECT COUNT(*)
  INTO   v_count
  FROM   enrollments
  WHERE  student_id = p_student_id
  AND    course_id  = p_course_id
  AND    status     = 'Active';
  IF v_count > 0 THEN
    RETURN 'ALREADY ENROLLED';
  END IF;

  IF fn_seats_left(p_course_id) <= 0 THEN
    RETURN 'COURSE FULL';
  END IF;

  -- R4: first digit of the number in the course code is 5
  IF TO_NUMBER(SUBSTR(REGEXP_SUBSTR(v_code, '[0-9]+'), 1, 1)) = 5
     AND NVL(v_gpa, 0) < 3.0 THEN
    RETURN 'GPA TOO LOW';
  END IF;

  RETURN 'OK';
END ;
/

-- ===========================================
-- Proof that every function works inside SQL
-- ===========================================
SELECT course_code,
       course_name,
       max_students,
       fn_seats_left(course_id) AS seats_left
FROM   courses
ORDER BY course_code;

SELECT student_id,
       fn_student_name(student_id)    AS student_name,
       gpa,
       fn_student_average(student_id) AS avg_score
FROM   students
ORDER BY student_id;

SELECT enrollment_id,
       score,
       fn_letter_grade(score) AS letter_grade
FROM   enrollments
WHERE  score IS NOT NULL
ORDER BY enrollment_id;

SELECT s.student_id,
       fn_student_name(s.student_id)          AS student_name,
       fn_can_enroll(s.student_id, 101)       AS can_enroll_101,
       fn_can_enroll(s.student_id, 115)       AS can_enroll_115
FROM   students s
ORDER BY s.student_id;

SELECT fn_student_name(99999)   AS unknown_student,
       fn_seats_left(99999)     AS unknown_course,
       fn_letter_grade(NULL)    AS null_grade,
       fn_can_enroll(9999, 101) AS missing_student
FROM   dual;