-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared, read-only functions usable from SQL (R5, R6)
-- Public  : letter_grade, round_score, student_name (2 versions),
--           seats_left (2 versions), format_rwf
-- Author  : Marwan Essameldin | ID: 28860
-- ===========================================
-- OVERLOADING: Oracle chooses the version at compile time by looking at the
-- number, data types and order of the actual parameters. student_name(NUMBER)
-- has one parameter, student_name(VARCHAR2,VARCHAR2) has two, so no ambiguity.
-- seats_left(NUMBER) vs seats_left(VARCHAR2) differ in data type.
-- Two versions that both take a single NUMBER would have identical signatures:
-- Oracle could not tell which one to call (PLS-00307 too many declarations).
-- Parameter NAMES and RETURN types are NOT part of the signature.
CREATE OR REPLACE PACKAGE reg_util_pkg AS
  FUNCTION letter_grade (p_score NUMBER) RETURN VARCHAR2;
  FUNCTION round_score  (p_score NUMBER) RETURN NUMBER;
  FUNCTION student_name (p_student_id NUMBER) RETURN VARCHAR2;
  FUNCTION student_name (p_first_name VARCHAR2, p_last_name VARCHAR2) RETURN VARCHAR2;
  FUNCTION seats_left   (p_course_id NUMBER) RETURN NUMBER;
  FUNCTION seats_left   (p_course_code VARCHAR2) RETURN NUMBER;
  FUNCTION format_rwf   (p_amount NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS

  -- letter_grade: R6. Param p_score. Returns A-F, NULL if score is NULL.
  FUNCTION letter_grade (p_score NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE
             WHEN p_score IS NULL THEN NULL
             WHEN p_score >= reg_constants_pkg.c_grade_a_min THEN 'A'
             WHEN p_score >= reg_constants_pkg.c_grade_b_min THEN 'B'
             WHEN p_score >= reg_constants_pkg.c_grade_c_min THEN 'C'
             WHEN p_score >= reg_constants_pkg.c_grade_d_min THEN 'D'
             ELSE 'F'
           END;
  END letter_grade;

  -- round_score: R5. Rounds to the nearest step (0.5).
  FUNCTION round_score (p_score NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN ROUND(p_score / reg_constants_pkg.c_round_step) * reg_constants_pkg.c_round_step;
  END round_score;

  -- student_name v1: name from STUDENTS, or 'Unknown student'.
  FUNCTION student_name (p_student_id NUMBER) RETURN VARCHAR2 IS
    v_name VARCHAR2(200);
  BEGIN
    SELECT first_name || ' ' || last_name INTO v_name
    FROM   students WHERE student_id = p_student_id;
    RETURN v_name;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN 'Unknown student';
  END student_name;

  -- student_name v2: builds name from two parts, trimmed, proper case.
  FUNCTION student_name (p_first_name VARCHAR2, p_last_name VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name));
  END student_name;

  -- seats_left v1: max_students - Active enrollments (R3). NULL if no course.
  FUNCTION seats_left (p_course_id NUMBER) RETURN NUMBER IS
    v_max   courses.max_students%TYPE;
    v_taken NUMBER;
  BEGIN
    SELECT max_students INTO v_max FROM courses WHERE course_id = p_course_id;
    SELECT COUNT(*) INTO v_taken FROM enrollments
    WHERE  course_id = p_course_id AND status = reg_constants_pkg.c_enr_active;
    RETURN v_max - v_taken;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
  END seats_left;

  -- seats_left v2: finds course_id by code, then calls version 1.
  FUNCTION seats_left (p_course_code VARCHAR2) RETURN NUMBER IS
    v_id courses.course_id%TYPE;
  BEGIN
    SELECT course_id INTO v_id FROM courses WHERE course_code = p_course_code;
    RETURN seats_left(v_id);
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
  END seats_left;

  -- format_rwf: 1500000 -> 'RWF 1,500,000'
  FUNCTION format_rwf (p_amount NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN 'RWF ' || TO_CHAR(NVL(p_amount, 0), 'FM999,999,999,990');
  END format_rwf;

END reg_util_pkg;
/
SHOW ERRORS

-- Proof: every function used inside ONE SELECT on real rows
SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id)               AS name_v1,
       reg_util_pkg.student_name(s.first_name, s.last_name)  AS name_v2,
       c.course_code,
       e.score,
       reg_util_pkg.round_score(e.score)                     AS rounded,
       reg_util_pkg.letter_grade(e.score)                    AS letter,
       reg_util_pkg.seats_left(c.course_id)                  AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code)                AS seats_by_code,
       reg_util_pkg.format_rwf(c.credits * 150000)           AS tuition_text
FROM   students s
JOIN   enrollments e ON e.student_id = s.student_id
JOIN   courses c     ON c.course_id  = e.course_id
WHERE  s.student_id BETWEEN 1001 AND 1010
ORDER BY s.student_id, c.course_code;
