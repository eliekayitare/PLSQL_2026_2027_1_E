-- Phase 1: Helper functions
-- Author : Nicolas Kavumbagu | ID: 28289


-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules : R6
-- Author : Nicolas Kavumbagu | ID: 28289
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
-- Purpose : returns "first name last name" of a student
-- Params : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 - the full name, or 'Unknown student' when the
--           student ID does not exist
-- Rules : (none - helper used by pr_enroll_student)
-- Author : Nicolas Kavumbagu | ID: 28289
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_name (
  p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2
IS
  v_name VARCHAR2(101);   -- first_name (50) + space + last_name (50)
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
-- Purpose : seats still free in a course
--           (max_students minus the Active enrollments)
-- Params : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER - seats left (0 or negative when full / overbooked),
--           or NULL when the course does not exist
-- Rules : R3
-- Author : Nicolas Kavumbagu | ID: 28289
-- ===========================================
CREATE OR REPLACE FUNCTION fn_seats_left (
  p_course_id IN courses.course_id%TYPE
) RETURN NUMBER
IS
  v_max_students courses.max_students%TYPE;
  v_active       NUMBER;
BEGIN
  SELECT max_students
  INTO   v_max_students
  FROM   courses
  WHERE  course_id = p_course_id;

  SELECT COUNT(*)
  INTO   v_active
  FROM   enrollments
  WHERE  course_id = p_course_id
  AND    status    = 'Active';

  RETURN v_max_students - v_active;
EXCEPTION
  WHEN NO_DATA_FOUND THEN      -- only the first query can raise it
    RETURN NULL;
END fn_seats_left;
/

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : average of a student's graded scores
-- Params : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER - average rounded to 2 decimals, or NULL when the
--           student has no graded enrollment (or does not exist)
-- Rules : R7 (used by pr_recalculate_gpa)
-- Author : Nicolas Kavumbagu | ID: 28289
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_average (
  p_student_id IN students.student_id%TYPE
) RETURN NUMBER
IS
  v_average NUMBER;
BEGIN
  -- AVG over zero rows returns NULL (it does not raise NO_DATA_FOUND)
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
-- Purpose : checks whether a student may enroll in a course and returns
--           the first rule that fails
-- Params : p_student_id IN students.student_id%TYPE
--           p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2 - 'OK', or the first failing check, in this order:
--           'STUDENT NOT FOUND', 'STUDENT NOT ACTIVE' (R1),
--           'COURSE NOT FOUND', 'ALREADY ENROLLED' (R2),
--           'COURSE FULL' (R3), 'GPA TOO LOW' (R4)
-- Rules : R1, R2, R3, R4
-- Author : Nicolas Kavumbagu | ID: 28289
-- ===========================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
  p_student_id IN students.student_id%TYPE,
  p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2
IS
  c_min_gpa_500   CONSTANT NUMBER := 3.0;   -- R4: minimum GPA for 500-level courses
  c_advanced_lvl  CONSTANT VARCHAR2(1) := '5';

  v_status        students.status%TYPE;
  v_gpa           students.gpa%TYPE;
  v_course_code   courses.course_code%TYPE;
  v_already       NUMBER;
  v_seats_left    NUMBER;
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
  IF NVL(v_status, 'x') <> 'Active' THEN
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

  -- 4. R2: no double enrollment
  SELECT COUNT(*)
  INTO   v_already
  FROM   enrollments
  WHERE  student_id = p_student_id
  AND    course_id  = p_course_id;

  IF v_already > 0 THEN
    RETURN 'ALREADY ENROLLED';
  END IF;

  -- 5. R3: a seat must be left (reuse fn_seats_left)
  v_seats_left := fn_seats_left(p_course_id);
  IF v_seats_left < 1 THEN
    RETURN 'COURSE FULL';
  END IF;

  -- 6. R4: 500-level courses (first digit of the number in the code is 5)
  --    need a GPA of at least 3.0
  IF REGEXP_SUBSTR(v_course_code, '[0-9]') = c_advanced_lvl
     AND NVL(v_gpa, 0) < c_min_gpa_500 THEN
    RETURN 'GPA TOO LOW';
  END IF;

  RETURN 'OK';
END fn_can_enroll;
/

-- One SELECT that calls each function on real rows
SELECT s.student_id,
       fn_student_name(s.student_id)                     AS student_name,
       fn_student_average(s.student_id)                  AS avg_score,
       fn_letter_grade(fn_student_average(s.student_id)) AS avg_letter,
       c.course_code,
       fn_seats_left(c.course_id)                        AS seats_left,
       fn_can_enroll(s.student_id, c.course_id)          AS can_enroll
FROM   students s
       CROSS JOIN courses c
WHERE  c.course_code = 'CS501';
