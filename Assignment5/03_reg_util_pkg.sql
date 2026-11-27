-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared, read-only functions (usable inside SELECT)
-- Public  : letter_grade, round_score, student_name (2 versions),
--           seats_left (2 versions), format_rwf
-- Author  : Keza Edwina | ID: 28073
-- ===========================================
-- OVERLOADING NOTE:
-- Oracle chooses the version at compile time from the number, order and
-- datatype family of the ACTUAL parameters of the call.
--   student_name(1001)          -> NUMBER, one parameter   -> version 1
--   student_name('ana','K')     -> two VARCHAR2 parameters -> version 2
--   seats_left(103)             -> NUMBER                  -> version 1
--   seats_left('CS202')         -> VARCHAR2                -> version 2
-- Two versions that both take a single NUMBER would not work: overloads
-- must differ in the number, order or datatype family of parameters.
-- Different parameter NAMES or a different RETURN type do not count, so
-- the call seats_left(103) would be ambiguous and fail (PLS-00307).
-- ===========================================
CREATE OR REPLACE PACKAGE reg_util_pkg AS
  FUNCTION letter_grade (p_score NUMBER) RETURN VARCHAR2;
  FUNCTION round_score  (p_score NUMBER) RETURN NUMBER;

  FUNCTION student_name (p_student_id NUMBER) RETURN VARCHAR2;
  FUNCTION student_name (p_first_name VARCHAR2, p_last_name VARCHAR2) RETURN VARCHAR2;

  FUNCTION seats_left (p_course_id NUMBER)    RETURN NUMBER;
  FUNCTION seats_left (p_course_code VARCHAR2) RETURN NUMBER;

  FUNCTION format_rwf (p_amount NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/
SHOW ERRORS

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

  -- letter_grade: purpose: letter for a score | param: p_score | rule: R6
  FUNCTION letter_grade (p_score NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE
             WHEN p_score IS NULL                              THEN NULL
             WHEN p_score >= reg_constants_pkg.c_grade_a_min   THEN 'A'
             WHEN p_score >= reg_constants_pkg.c_grade_b_min   THEN 'B'
             WHEN p_score >= reg_constants_pkg.c_grade_c_min   THEN 'C'
             WHEN p_score >= reg_constants_pkg.c_grade_d_min   THEN 'D'
             ELSE 'F'
           END;
  END letter_grade;

  -- round_score: purpose: round to nearest step | param: p_score | rule: R5
  FUNCTION round_score (p_score NUMBER) RETURN NUMBER IS
  BEGIN
    IF p_score IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN ROUND(p_score / reg_constants_pkg.c_score_step)
           * reg_constants_pkg.c_score_step;
  END round_score;

  -- student_name (v1): purpose: name from ID | param: p_student_id
  FUNCTION student_name (p_student_id NUMBER) RETURN VARCHAR2 IS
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

  -- student_name (v2): purpose: name from parts, trimmed, proper case
  FUNCTION student_name (p_first_name VARCHAR2, p_last_name VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN INITCAP(TRIM(p_first_name) || ' ' || TRIM(p_last_name));
  END student_name;

  -- seats_left (v1): purpose: free seats | param: p_course_id | rule: R3
  FUNCTION seats_left (p_course_id NUMBER) RETURN NUMBER IS
    v_max    courses.max_students%TYPE;
    v_active NUMBER;
  BEGIN
    SELECT max_students INTO v_max FROM courses WHERE course_id = p_course_id;
    SELECT COUNT(*) INTO v_active
    FROM   enrollments
    WHERE  course_id = p_course_id
    AND    status    = reg_constants_pkg.c_enroll_active;
    RETURN v_max - v_active;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END seats_left;

  -- seats_left (v2): purpose: free seats by code | calls v1, no repeated logic
  FUNCTION seats_left (p_course_code VARCHAR2) RETURN NUMBER IS
    v_id courses.course_id%TYPE;
  BEGIN
    SELECT course_id INTO v_id
    FROM   courses
    WHERE  UPPER(course_code) = UPPER(TRIM(p_course_code));
    RETURN seats_left(v_id);
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END seats_left;

  -- format_rwf: purpose: amount as text, e.g. RWF 1,500,000
  FUNCTION format_rwf (p_amount NUMBER) RETURN VARCHAR2 IS
  BEGIN
    IF p_amount IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN 'RWF ' || TO_CHAR(p_amount, 'FM999,999,999,999,990');
  END format_rwf;

END reg_util_pkg;
/
SHOW ERRORS

-- ---------- Proof: every function used in one SELECT on real rows ----------
SET LINESIZE 200
COLUMN name_v1 FORMAT A22
COLUMN name_v2 FORMAT A22
SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id)                    AS name_v1,
       reg_util_pkg.student_name(s.first_name, s.last_name)       AS name_v2,
       e.score,
       reg_util_pkg.round_score(e.score)                          AS rounded,
       reg_util_pkg.letter_grade(e.score)                         AS grade,
       c.course_code,
       reg_util_pkg.seats_left(c.course_id)                       AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code)                     AS seats_by_code,
       reg_util_pkg.format_rwf(c.credits * reg_constants_pkg.c_tuition_per_credit)                AS tuition_fmt
FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
JOIN   courses  c ON c.course_id  = e.course_id
WHERE  ROWNUM <= 10;
