-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared helper functions of the Registrar Module. They never
--           change data, so they can be used inside SELECT statements.
-- Public  : letter_grade, round_score,
--           student_name (2 versions: by ID / by first+last name),
--           seats_left   (2 versions: by course ID / by course code),
--           format_rwf
-- Rules   : R3, R5, R6 (fixed values come from reg_constants_pkg)
-- Author  : SINGIZWA Benitha | ID: 27908
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

CREATE OR REPLACE PACKAGE reg_util_pkg AS

  -- OVERLOADING: how Oracle chooses the version
  -- ------------------------------------------
  -- Several subprograms may share a name inside a package. At compile time
  -- Oracle compares the actual arguments of the call with each version and
  -- picks the one whose formal parameters match in NUMBER and DATATYPE FAMILY:
  --   student_name(1001)              -> version 1 (one NUMBER)
  --   student_name('ana', 'UWASE')    -> version 2 (two VARCHAR2)  [different count]
  --   seats_left(103)                 -> version 1 (NUMBER)
  --   seats_left('CS202')             -> version 2 (VARCHAR2)      [different type family]
  -- The parameter NAMES (p_course_id / p_course_code) and the return type do
  -- NOT take part in the choice. Therefore two versions that both take ONE
  -- NUMBER parameter would not work: the two headers would be identical for
  -- Oracle, so a call such as seats_left(103) could not be resolved (the
  -- package would not compile, or the call would fail with PLS-00307
  -- "too many declarations match"). Different names alone never make an
  -- overload valid.

  -- R6: letter grade of a score; NULL for a NULL score
  FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2;

  -- R5: score rounded to the nearest step (0.5)
  FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER;

  -- version 1: name of a student by ID, 'Unknown student' if not found
  FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2;

  -- version 2: name built from two parts, trimmed and in proper case
  FUNCTION student_name (p_first_name IN VARCHAR2,
                         p_last_name  IN VARCHAR2) RETURN VARCHAR2;

  -- version 1: max_students - Active enrollments (R3); NULL if no such course
  FUNCTION seats_left (p_course_id IN NUMBER) RETURN NUMBER;

  -- version 2: the same, found by course code (calls version 1)
  FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER;

  -- amount as text, e.g. 'RWF 1,500,000'
  FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2;

END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

  -- ===========================================
  -- FUNCTION: letter_grade
  -- Purpose : converts a score to a letter grade
  -- Params  : p_score IN NUMBER
  -- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
  -- Rules   : R6
  -- ===========================================
  FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE
             WHEN p_score IS NULL                               THEN NULL
             WHEN p_score >= reg_constants_pkg.c_grade_a_min    THEN 'A'
             WHEN p_score >= reg_constants_pkg.c_grade_b_min    THEN 'B'
             WHEN p_score >= reg_constants_pkg.c_grade_c_min    THEN 'C'
             WHEN p_score >= reg_constants_pkg.c_grade_d_min    THEN 'D'
             ELSE 'F'
           END;
  END letter_grade;

  -- ===========================================
  -- FUNCTION: round_score
  -- Purpose : rounds a score to the nearest 0.5 (the step is a constant)
  -- Params  : p_score IN NUMBER
  -- Returns : NUMBER (NULL for a NULL score)
  -- Rules   : R5 (rounding part; the 0-100 range check is done by
  --           registrar_pkg.record_score)
  -- ===========================================
  FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER IS
  BEGIN
    IF p_score IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN ROUND(p_score / reg_constants_pkg.c_score_step)
           * reg_constants_pkg.c_score_step;
  END round_score;

  -- ===========================================
  -- FUNCTION: student_name (version 1)
  -- Purpose : first and last name of a student
  -- Params  : p_student_id IN NUMBER
  -- Returns : 'First Last', or 'Unknown student' if the ID does not exist
  -- ===========================================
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

  -- ===========================================
  -- FUNCTION: student_name (version 2)
  -- Purpose : builds a name from two text parts
  -- Params  : p_first_name IN VARCHAR2, p_last_name IN VARCHAR2
  -- Returns : trimmed name in proper case, e.g. '  ana ' + 'UWASE' -> 'Ana Uwase'
  -- ===========================================
  FUNCTION student_name (p_first_name IN VARCHAR2,
                         p_last_name  IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN TRIM(INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name)));
  END student_name;

  -- ===========================================
  -- FUNCTION: seats_left (version 1)
  -- Purpose : seats still available in a course
  -- Params  : p_course_id IN NUMBER
  -- Returns : max_students - number of Active enrollments,
  --           or NULL if the course does not exist
  -- Rules   : R3
  -- ===========================================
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
    AND    status    = reg_constants_pkg.c_enrollment_active;

    RETURN v_max - v_active;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END seats_left;

  -- ===========================================
  -- FUNCTION: seats_left (version 2)
  -- Purpose : the same calculation, starting from the course code
  -- Params  : p_course_code IN VARCHAR2 (case-insensitive, e.g. 'CS202')
  -- Returns : NUMBER, or NULL if the code does not exist
  -- Rules   : R3. Finds the course_id, then CALLS version 1 (no repeated logic)
  -- ===========================================
  FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER IS
    v_course_id courses.course_id%TYPE;
  BEGIN
    SELECT course_id
    INTO   v_course_id
    FROM   courses
    WHERE  UPPER(course_code) = UPPER(TRIM(p_course_code));

    RETURN seats_left(v_course_id);      -- NUMBER argument -> version 1
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END seats_left;

  -- ===========================================
  -- FUNCTION: format_rwf
  -- Purpose : formats an amount of money as text
  -- Params  : p_amount IN NUMBER
  -- Returns : e.g. 'RWF 1,500,000' (NULL for a NULL amount)
  -- ===========================================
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

-- ---------------------------------------------------------------------
-- Proof: ONE query that calls every function on real rows (inside SQL).
-- The amount passed to format_rwf is credits * 150000 only for display here.
-- ---------------------------------------------------------------------
SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id)                    AS name_v1,
       reg_util_pkg.student_name(s.first_name, s.last_name)       AS name_v2,
       c.course_code,
       e.score,
       reg_util_pkg.round_score(e.score)                          AS rounded,
       reg_util_pkg.letter_grade(e.score)                         AS letter,
       reg_util_pkg.seats_left(c.course_id)                       AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code)                     AS seats_by_code,
       reg_util_pkg.format_rwf(c.credits * 150000)                AS course_fee
FROM   students s
       JOIN enrollments e ON e.student_id = s.student_id
       JOIN courses c     ON c.course_id  = e.course_id
WHERE  s.student_id BETWEEN 1001 AND 1005
ORDER  BY s.student_id, c.course_code;

-- Edge cases
SELECT reg_util_pkg.student_name(9999)                  AS unknown_student,
       reg_util_pkg.student_name('  jEAN-pierre ', 'nSENGIMANA') AS proper_case,
       reg_util_pkg.seats_left(999)                     AS no_such_id,
       reg_util_pkg.seats_left('XX999')                 AS no_such_code,
       reg_util_pkg.letter_grade(NULL)                  AS null_grade,
       reg_util_pkg.round_score(87.3)                   AS r_87_3,
       reg_util_pkg.format_rwf(1500000)                 AS rwf
FROM   dual;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REG_UTIL_PKG'
ORDER  BY object_type;
