-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params  : p_score IN enrollments.score%TYPE
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================
CREATE OR REPLACE FUNCTION fn_letter_grade (
  p_score IN enrollments.score%TYPE
) RETURN VARCHAR2
IS
BEGIN
  RETURN CASE
           WHEN p_score IS NULL THEN NULL
           WHEN p_score >= 90   THEN 'A'
           WHEN p_score >= 80   THEN 'B'
           WHEN p_score >= 70   THEN 'C'
           WHEN p_score >= 60   THEN 'D'
           ELSE                      'F'
         END;
END fn_letter_grade;
/

SELECT fn_letter_grade(95)    AS a,
       fn_letter_grade(90)    AS a_edge,
       fn_letter_grade(89.99) AS b,
       fn_letter_grade(75)    AS c,
       fn_letter_grade(60)    AS d,
       fn_letter_grade(59.5)  AS f,
       fn_letter_grade(NULL)  AS null_score
FROM   dual;

-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : returns a student's first and last name
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 full name, or 'Unknown student' if the ID does not exist
-- Rules   : helper used in messages (R8)
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_name (
  p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2
IS
  v_name VARCHAR2(101);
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

SELECT fn_student_name(1001) AS real_student,
       fn_student_name(9999) AS fake_student
FROM   dual;

-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : number of free seats left in a course
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER (max_students - Active enrollments),
--           or NULL if the course does not exist
-- Rules   : R3
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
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

SELECT course_code,
       max_students,
       fn_seats_left(course_id) AS seats_left,
       fn_seats_left(999)       AS fake_course
FROM   courses
ORDER BY seats_left;

-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : average of a student's graded scores
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER rounded to 2 decimal places,
--           or NULL if the student has nothing graded
-- Rules   : R7 (used to calculate the GPA)
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================
CREATE OR REPLACE FUNCTION fn_student_average (
  p_student_id IN students.student_id%TYPE
) RETURN NUMBER
IS
  v_avg NUMBER;
BEGIN
  SELECT ROUND(AVG(score), 2)
  INTO   v_avg
  FROM   enrollments
  WHERE  student_id = p_student_id
  AND    score IS NOT NULL;

  RETURN v_avg;
END fn_student_average;
/

SELECT fn_student_name(1001)    AS student_1001,
       fn_student_average(1001) AS avg_1001,
       fn_student_name(1050)    AS student_1050,
       fn_student_average(1050) AS avg_1050,
       fn_student_average(9999) AS avg_fake
FROM   dual;

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : checks if a student is allowed to enroll in a course
-- Params  : p_student_id IN students.student_id%TYPE
--           p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2 'OK', or the first rule that fails:
--           'STUDENT NOT FOUND', 'STUDENT NOT ACTIVE', 'COURSE NOT FOUND',
--           'ALREADY ENROLLED', 'COURSE FULL', 'GPA TOO LOW'
-- Rules   : R1, R2, R3 (uses fn_seats_left), R4
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================
CREATE OR REPLACE FUNCTION fn_can_enroll (
  p_student_id IN students.student_id%TYPE,
  p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2
IS
  v_status      students.status%TYPE;
  v_gpa         students.gpa%TYPE;
  v_course_code courses.course_code%TYPE;
  v_count       NUMBER;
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

  IF v_status IS NULL OR v_status <> 'Active' THEN
    RETURN 'STUDENT NOT ACTIVE';
  END IF;

  BEGIN
    SELECT course_code
    INTO   v_course_code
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
  AND    course_id  = p_course_id;

  IF v_count > 0 THEN
    RETURN 'ALREADY ENROLLED';
  END IF;

  IF fn_seats_left(p_course_id) <= 0 THEN
    RETURN 'COURSE FULL';
  END IF;

  IF SUBSTR(REGEXP_SUBSTR(v_course_code, '[0-9]+'), 1, 1) = '5'
     AND NVL(v_gpa, 0) < 3.0 THEN
    RETURN 'GPA TOO LOW';
  END IF;

  RETURN 'OK';
END fn_can_enroll;
/

SELECT fn_can_enroll(1010, 103) AS t1,
       fn_can_enroll(1001, 101) AS t2,
       fn_can_enroll(1016, 110) AS t3,
       fn_can_enroll(9999, 101) AS t6,
       fn_can_enroll(1030, 999) AS t7
FROM   dual;

SELECT e.enrollment_id,
       fn_student_name(e.student_id)            AS student,
       c.course_code,
       e.score,
       fn_letter_grade(e.score)                 AS letter,
       fn_seats_left(e.course_id)               AS seats_left,
       fn_student_average(e.student_id)         AS student_avg,
       fn_can_enroll(e.student_id, e.course_id) AS can_enroll
FROM   enrollments e
JOIN   courses c ON c.course_id = e.course_id
WHERE  e.enrollment_id <= 10
ORDER BY e.enrollment_id;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('FN_LETTER_GRADE','FN_STUDENT_NAME','FN_SEATS_LEFT',
                       'FN_STUDENT_AVERAGE','FN_CAN_ENROLL')
ORDER BY object_name;