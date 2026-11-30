-- ============================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared helper functions of the Registrar Module
--           (letter grade, score rounding, student name,
--            seats left, money formatting). None of them
--            changes data, so all can be used inside SELECT.
-- Public  : letter_grade, round_score,
--           student_name (2 versions), seats_left (2 versions),
--           format_rwf
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
CREATE OR REPLACE PACKAGE reg_util_pkg AS

  FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2;

  FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER;

  -- OVERLOADING EXPLANATION:
  -- Oracle decides which version to run at compile time by looking at the
  -- NUMBER and TYPE of the parameters in the call. student_name(1001) has
  -- one NUMBER argument, so version 1 runs. student_name('Ann','Lee') has
  -- two VARCHAR2 arguments, so version 2 runs. The same happens for
  -- seats_left: seats_left(103) is a NUMBER (course id) and
  -- seats_left('CS202') is a VARCHAR2 (course code).
  -- Two versions that both take a single NUMBER parameter would NOT work,
  -- because the calls would look identical to Oracle (same name, same
  -- number of parameters, same data type), so it could not choose between
  -- them and the compiler would raise an error. Overloaded versions must
  -- differ in the number, order or type family of their parameters.
  -- Different parameter NAMES or a different RETURN type are not enough.
  FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2;
  FUNCTION student_name (p_first_name IN VARCHAR2,
                         p_last_name  IN VARCHAR2) RETURN VARCHAR2;

  FUNCTION seats_left (p_course_id   IN NUMBER)   RETURN NUMBER;
  FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER;

  FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2;

END reg_util_pkg;
/

SHOW ERRORS






CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

  -- ------------------------------------------------------------
  -- letter_grade
  -- Purpose : convert a score to a letter grade
  -- Params  : p_score (IN NUMBER)
  -- Rules   : R6 (A>=90, B>=80, C>=70, D>=60, else F); NULL -> NULL
  -- ------------------------------------------------------------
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

  -- ------------------------------------------------------------
  -- round_score
  -- Purpose : round a score to the nearest 0.5
  -- Params  : p_score (IN NUMBER)
  -- Rules   : R5 (rounding step from reg_constants_pkg)
  -- ------------------------------------------------------------
  FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN ROUND(p_score / reg_constants_pkg.c_score_step)
           * reg_constants_pkg.c_score_step;
  END round_score;

  -- ------------------------------------------------------------
  -- student_name (version 1)
  -- Purpose : first and last name of a student by id
  -- Params  : p_student_id (IN NUMBER)
  -- Rules   : returns 'Unknown student' when the id does not exist
  -- ------------------------------------------------------------
  FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2 IS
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
  END student_name;

  -- ------------------------------------------------------------
  -- student_name (version 2)
  -- Purpose : build a name from two parts, trimmed, proper case
  -- Params  : p_first_name, p_last_name (IN VARCHAR2)
  -- Rules   : INITCAP(TRIM(...)) on each part
  -- ------------------------------------------------------------
  FUNCTION student_name (p_first_name IN VARCHAR2,
                         p_last_name  IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name));
  END student_name;

  -- ------------------------------------------------------------
  -- seats_left (version 1)
  -- Purpose : free seats in a course (by course id)
  -- Params  : p_course_id (IN NUMBER)
  -- Rules   : R3 (max_students minus Active enrollments);
  --           NULL if the course does not exist
  -- ------------------------------------------------------------
  FUNCTION seats_left (p_course_id IN NUMBER) RETURN NUMBER IS
    v_max   courses.max_students%TYPE;
    v_taken NUMBER;
  BEGIN
    SELECT max_students
    INTO   v_max
    FROM   courses
    WHERE  course_id = p_course_id;

    SELECT COUNT(*)
    INTO   v_taken
    FROM   enrollments
    WHERE  course_id = p_course_id
    AND    status    = reg_constants_pkg.c_enrollment_active;

    RETURN v_max - v_taken;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END seats_left;

  -- ------------------------------------------------------------
  -- seats_left (version 2)
  -- Purpose : free seats in a course (by course code)
  -- Params  : p_course_code (IN VARCHAR2)
  -- Rules   : finds the course id, then calls version 1 so the
  --           calculation exists only once; NULL if no such course
  -- ------------------------------------------------------------
  FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER IS
    v_course_id courses.course_id%TYPE;
  BEGIN
    SELECT course_id
    INTO   v_course_id
    FROM   courses
    WHERE  UPPER(course_code) = UPPER(TRIM(p_course_code));

    RETURN seats_left(v_course_id);
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END seats_left;

  -- ------------------------------------------------------------
  -- format_rwf
  -- Purpose : show an amount as text, e.g. 'RWF 1,500,000'
  -- Params  : p_amount (IN NUMBER)
  -- Rules   : NULL -> NULL
  -- ------------------------------------------------------------
  FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    IF p_amount IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN 'RWF ' || TO_CHAR(p_amount, 'FM999,999,999,999,990');
  END format_rwf;

END reg_util_pkg;
/

SHOW ERRORS












SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REG_UTIL_PKG'
ORDER BY object_type;





SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id)               AS name_by_id,
       reg_util_pkg.student_name(s.first_name, s.last_name)  AS name_by_parts,
       c.course_code,
       e.score,
       reg_util_pkg.round_score(e.score)                     AS rounded,
       reg_util_pkg.letter_grade(e.score)                    AS grade,
       reg_util_pkg.seats_left(c.course_id)                  AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code)                AS seats_by_code,
       reg_util_pkg.format_rwf(c.credits * 150000)           AS course_tuition
FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
JOIN   courses  c ON c.course_id  = e.course_id
WHERE  s.student_id BETWEEN 1001 AND 1005
ORDER BY s.student_id, c.course_code;






SELECT reg_util_pkg.student_name(99999)                       AS unknown_student,
       reg_util_pkg.student_name('  jOHN ', 'doE')            AS proper_case,
       reg_util_pkg.seats_left(99999)                         AS no_course_id,
       reg_util_pkg.seats_left('XX999')                       AS no_course_code,
       reg_util_pkg.seats_left(103)                           AS seats_103,
       reg_util_pkg.seats_left('CS202')                       AS seats_cs202,
       reg_util_pkg.letter_grade(NULL)                        AS null_grade,
       reg_util_pkg.letter_grade(87.5)                        AS grade_87_5,
       reg_util_pkg.round_score(87.3)                         AS rounded_87_3,
       reg_util_pkg.format_rwf(1500000)                       AS money
FROM   dual;




