-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared read-only functions, usable in SQL (R5, R6)
-- Public  : letter_grade, round_score,
--           student_name (2 versions), seats_left (2 versions),
--           format_rwf
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
-- How Oracle chooses an overloaded version:
--   Oracle compares the number, order and data type family of the
--   parameters in the call with every declaration of that name and
--   runs the one that matches. student_name(1061) has one NUMBER
--   argument, so version 1 runs; student_name('Ann', 'Lee') has two
--   VARCHAR2 arguments, so version 2 runs. seats_left(103) runs
--   version 1 (NUMBER) and seats_left('CS202') runs version 2
--   (VARCHAR2). Two versions that both take a single NUMBER would
--   not work: only the parameter NAMES would differ, and Oracle
--   decides by the position and data type of the arguments, not by
--   the names, so the call would be ambiguous (PLS-00307) and the
--   second declaration would not be accepted.
-- ===========================================
CREATE OR REPLACE PACKAGE reg_util_pkg AS
  FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2;
  FUNCTION round_score  (p_score IN NUMBER) RETURN NUMBER;
  FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2;
  FUNCTION student_name (p_first_name IN VARCHAR2,
                         p_last_name  IN VARCHAR2) RETURN VARCHAR2;
  FUNCTION seats_left   (p_course_id IN NUMBER) RETURN NUMBER;
  FUNCTION seats_left   (p_course_code IN VARCHAR2) RETURN NUMBER;
  FUNCTION format_rwf   (p_amount IN NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

  -- -----------------------------------------
  -- letter_grade
  -- Purpose : convert a score to a letter grade
  -- Params  : p_score - score 0-100 (NULL gives NULL)
  -- Rules   : R6
  -- -----------------------------------------
  FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    IF p_score IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN CASE
             WHEN p_score >= reg_constants_pkg.c_grade_a_min THEN 'A'
             WHEN p_score >= reg_constants_pkg.c_grade_b_min THEN 'B'
             WHEN p_score >= reg_constants_pkg.c_grade_c_min THEN 'C'
             WHEN p_score >= reg_constants_pkg.c_grade_d_min THEN 'D'
             ELSE 'F'
           END;
  END letter_grade;

  -- -----------------------------------------
  -- round_score
  -- Purpose : round a score to the nearest 0.5
  -- Params  : p_score - score to round
  -- Rules   : R5
  -- -----------------------------------------
  FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN ROUND(p_score / reg_constants_pkg.c_score_step)
           * reg_constants_pkg.c_score_step;
  END round_score;

  -- -----------------------------------------
  -- student_name (version 1)
  -- Purpose : first and last name of a student
  -- Params  : p_student_id - student identifier
  -- Rules   : returns 'Unknown student' when not found
  -- -----------------------------------------
  FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2 IS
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
  END student_name;

  -- -----------------------------------------
  -- student_name (version 2)
  -- Purpose : build the same name from two parts
  -- Params  : p_first_name, p_last_name
  -- Rules   : trimmed and in proper case
  -- -----------------------------------------
  FUNCTION student_name (p_first_name IN VARCHAR2,
                         p_last_name  IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name));
  END student_name;

  -- -----------------------------------------
  -- seats_left (version 1)
  -- Purpose : free seats in a course
  -- Params  : p_course_id - course identifier
  -- Rules   : R3 (max_students minus Active enrollments);
  --           NULL if the course does not exist
  -- -----------------------------------------
  FUNCTION seats_left (p_course_id IN NUMBER) RETURN NUMBER IS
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
    AND    status    = reg_constants_pkg.c_enroll_active;

    RETURN v_max - v_active;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END seats_left;

  -- -----------------------------------------
  -- seats_left (version 2)
  -- Purpose : free seats in a course found by its code
  -- Params  : p_course_code - e.g. 'CS202'
  -- Rules   : R3; calls version 1; NULL if code not found
  -- -----------------------------------------
  FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER IS
    v_course_id courses.course_id%TYPE;
  BEGIN
    SELECT course_id
    INTO   v_course_id
    FROM   courses
    WHERE  course_code = p_course_code;

    RETURN seats_left(v_course_id);
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END seats_left;

  -- -----------------------------------------
  -- format_rwf
  -- Purpose : amount as text, e.g. 'RWF 1,500,000'
  -- Params  : p_amount - amount in Rwandan francs
  -- Rules   : R10 display
  -- -----------------------------------------
  FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN 'RWF ' || TO_CHAR(p_amount, 'FM999G999G999G990');
  END format_rwf;

END reg_util_pkg;
/

-- -------------------------------------------
-- Proof: every function called inside one SELECT on real rows
-- -------------------------------------------
SELECT e.enrollment_id,
       reg_util_pkg.student_name(s.student_id)                 AS name_by_id,
       reg_util_pkg.student_name(s.first_name, s.last_name)    AS name_by_parts,
       e.score,
       reg_util_pkg.round_score(e.score)                       AS rounded_score,
       reg_util_pkg.letter_grade(e.score)                      AS letter,
       reg_util_pkg.seats_left(c.course_id)                    AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code)                  AS seats_by_code,
       reg_util_pkg.format_rwf(c.credits * 150000)             AS tuition_text
FROM   enrollments e
       JOIN students s ON s.student_id = e.student_id
       JOIN courses  c ON c.course_id  = e.course_id
WHERE  ROWNUM <= 10
ORDER  BY e.enrollment_id;
