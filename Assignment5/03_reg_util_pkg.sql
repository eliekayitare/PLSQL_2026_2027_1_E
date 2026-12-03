-- ================================================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared read-only functions (grade, rounding, names,
--           free seats, RWF format), usable inside SELECT
-- Public  : letter_grade, round_score, student_name (2 versions),
--           seats_left (2 versions), format_rwf
-- Author  : Munyemana Umuhoza Delice Christella | ID: 28208
-- ===============================================================
-- How Oracle knows which version to run:
-- It looks at what I pass in. student_name(1001) has one number,
-- so Oracle runs the version that takes an id. student_name('Jane','Doe')
-- has two texts, so it runs the other one. Same for seats_left:
-- seats_left(5) is a number (course id), seats_left('CS202') is text

-- Why two versions with a single NUMBER would not work:
-- If both took one NUMBER, a call like seats_left(5) would fit both of
-- them and Oracle could not decide which one I mean. Only the parameter
-- list tells the versions apart, not the names or the return type, so Oracle refuses it.

CREATE OR REPLACE PACKAGE reg_util_pkg AS

  -- Letter grade of a score (R6), NULL for a NULL score
  FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2;

  -- Score rounded to the nearest 0.5 (R5)
  FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER;

  -- Student name by id, or 'Unknown student'
  FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2;

  -- Name built from two parts, trimmed and in proper case
  FUNCTION student_name (p_first_name IN VARCHAR2,
                         p_last_name  IN VARCHAR2) RETURN VARCHAR2;

  -- Free seats of a course found by id; NULL if the course is missing
  FUNCTION seats_left (p_course_id IN NUMBER) RETURN NUMBER;

  -- Free seats of a course found by code (calls the id version)
  FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER;

  -- Amount as text, e.g. 'RWF 1,500,000'
  FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2;

END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

  -- -------------------------------------------------------------------
  -- letter_grade
  -- Purpose : convert a score to A, B, C, D or F
  -- Params  : p_score (IN NUMBER)
  -- Rules   : R6 (boundaries from reg_constants_pkg); NULL in, NULL out
  -- -------------------------------------------------------------------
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

  -- --------------------------------------------------------------------
  -- round_score
  -- Purpose : round a score to the nearest 0.5
  -- Params  : p_score (IN NUMBER)
  -- Rules   : R5 (step from reg_constants_pkg); NULL in, NULL out
  -- -------------------------------------------------------------------
  FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER IS
  BEGIN
    IF p_score IS NULL THEN
      RETURN NULL;
    END IF;

    RETURN ROUND(p_score / reg_constants_pkg.c_score_step)
           * reg_constants_pkg.c_score_step;
  END round_score;

  -- ----------------------------------------------------------------
  -- student_name (version 1)
  -- Purpose : first and last name of a student found by id
  -- Params  : p_student_id (IN NUMBER)
  -- Rules   : returns 'Unknown student' if the id does not exist
  -- ------------------------------------------------------------------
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

  -- -----------------------------------------------------------------
  -- student_name (version 2)
  -- Purpose : build a name from two parts, trimmed, proper case
  -- Params  : p_first_name, p_last_name (IN VARCHAR2)
  -- Rules   : no table access; same result format as version 1
  -- ------------------------------------------------------------------
  FUNCTION student_name (p_first_name IN VARCHAR2,
                         p_last_name  IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name));
  END student_name;

  -- ----------------------------------------------------------------
  -- seats_left (version 1)
  -- Purpose : max_students minus Active enrollments of a course
  -- Params  : p_course_id (IN NUMBER)
  -- Rules   : R3 (capacity); NULL if the course does not exist
  -- ---------------------------------------------------------------
  FUNCTION seats_left (p_course_id IN NUMBER) RETURN NUMBER IS
    v_seats NUMBER;
  BEGIN
    SELECT c.max_students - COUNT(e.enrollment_id)
    INTO   v_seats
    FROM   courses c
    LEFT JOIN enrollments e
           ON e.course_id = c.course_id
          AND e.status    = reg_constants_pkg.c_enroll_active
    WHERE  c.course_id = p_course_id
    GROUP BY c.max_students;

    RETURN v_seats;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END seats_left;

  -- -----------------------------------------------------------------
  -- seats_left (version 2)
  -- Purpose : same as version 1, found by course code (e.g. 'CS202')
  -- Params  : p_course_code (IN VARCHAR2)
  -- Rules   : R3; NULL if the code does not exist; calls version 1
  --           so the calculation exists in one place only
  -- -----------------------------------------------------------------
  FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER IS
    v_course_id courses.course_id%TYPE;
  BEGIN
    SELECT course_id
    INTO   v_course_id
    FROM   courses
    WHERE  UPPER(course_code) = UPPER(TRIM(p_course_code));

    RETURN seats_left(v_course_id);   -- NUMBER argument: version 1
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END seats_left;

  -- -----------------------------------------------------------------
  -- format_rwf
  -- Purpose : show an amount as text, e.g. 'RWF 1,500,000'
  -- Params  : p_amount (IN NUMBER)
  -- Rules   : R10 display; NULL in, NULL out; rounded to whole RWF
  -- -----------------------------------------------------------------
  FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    IF p_amount IS NULL THEN
      RETURN NULL;
    END IF;

    RETURN 'RWF ' || TO_CHAR(p_amount, 'FM999,999,999,999,990');
  END format_rwf;

END reg_util_pkg;
/
SHOW ERRORS PACKAGE reg_util_pkg
SHOW ERRORS PACKAGE BODY reg_util_pkg

SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id)                 AS name_v1,
       reg_util_pkg.student_name(s.first_name, s.last_name)    AS name_v2,
       c.course_code,
       reg_util_pkg.seats_left(c.course_id)                    AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code)                  AS seats_by_code,
       e.score,
       reg_util_pkg.round_score(e.score)                       AS rounded,
       reg_util_pkg.letter_grade(e.score)                      AS grade,
       reg_util_pkg.format_rwf(c.credits * 150000)             AS course_tuition
FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
JOIN   courses  c ON c.course_id  = e.course_id
WHERE  s.student_id BETWEEN 1001 AND 1010
ORDER BY s.student_id, c.course_code
FETCH FIRST 12 ROWS ONLY;

SELECT reg_util_pkg.student_name(999999)               AS unknown_student,
       reg_util_pkg.student_name('  jane ', ' DOE')    AS proper_case,
       reg_util_pkg.seats_left(999999)                 AS missing_course_id,
       reg_util_pkg.seats_left('XX000')                AS missing_course_code,
       reg_util_pkg.letter_grade(NULL)                 AS null_grade,
       reg_util_pkg.round_score(85.3)                  AS rounded_853,
       reg_util_pkg.format_rwf(1500000)                AS rwf
FROM dual;
