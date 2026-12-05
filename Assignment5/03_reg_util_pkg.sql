-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared read-only helper functions (R3, R5, R6, R10)
-- Public  : letter_grade, round_score, student_name (2 versions),
--           seats_left (2 versions), format_rwf
-- Author  : Barahira Shimwa Organ | ID: 28993
-- ===========================================
CREATE OR REPLACE PACKAGE reg_util_pkg IS
  FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2;
  FUNCTION round_score  (p_score IN NUMBER) RETURN NUMBER;

  FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2;
  FUNCTION student_name (p_first_name IN VARCHAR2,
                         p_last_name  IN VARCHAR2) RETURN VARCHAR2;

  FUNCTION seats_left (p_course_id   IN NUMBER)   RETURN NUMBER;
  FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER;

  FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2;

  -- OVERLOADING NOTE
  -- Oracle chooses the version when the call is compiled, from the number of
  -- arguments and their data types. student_name(1010) has one NUMBER, so
  -- version 1 runs; student_name('Jack', 'Anderson') has two VARCHAR2 values,
  -- so version 2 runs. seats_left(103) runs the NUMBER version and
  -- seats_left('CS202') the VARCHAR2 version.
  -- Two versions that both take a single NUMBER would not work: they would
  -- have the same signature, so a call such as seats_left(103) could match
  -- both and Oracle could not decide which one to run. Only the parameter
  -- name would differ, and names do not count; the number or the data type
  -- of the parameters must differ.
END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg IS

  -- -------------------------------------------
  -- letter_grade: score -> A-F, NULL for NULL (R6)
  -- -------------------------------------------
  FUNCTION letter_grade (p_score IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE
             WHEN p_score IS NULL                     THEN NULL
             WHEN p_score >= reg_constants_pkg.c_grade_a THEN 'A'
             WHEN p_score >= reg_constants_pkg.c_grade_b THEN 'B'
             WHEN p_score >= reg_constants_pkg.c_grade_c THEN 'C'
             WHEN p_score >= reg_constants_pkg.c_grade_d THEN 'D'
             ELSE 'F'
           END;
  END letter_grade;

  -- -------------------------------------------
  -- round_score: nearest 0.5 (R5); NULL stays NULL
  -- -------------------------------------------
  FUNCTION round_score (p_score IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN ROUND(p_score / reg_constants_pkg.c_round_step)
           * reg_constants_pkg.c_round_step;
  END round_score;

  -- -------------------------------------------
  -- student_name v1: by ID, or 'Unknown student'
  -- -------------------------------------------
  FUNCTION student_name (p_student_id IN NUMBER) RETURN VARCHAR2 IS
    v_first students.first_name%TYPE;
    v_last  students.last_name%TYPE;
  BEGIN
    SELECT first_name, last_name INTO v_first, v_last
      FROM students WHERE student_id = p_student_id;
    RETURN student_name(v_first, v_last);      -- reuses version 2
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN 'Unknown student';
  END student_name;

  -- -------------------------------------------
  -- student_name v2: trimmed, proper case
  -- -------------------------------------------
  FUNCTION student_name (p_first_name IN VARCHAR2,
                         p_last_name  IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name));
  END student_name;

  -- -------------------------------------------
  -- seats_left v1: max_students - Active enrollments (R3)
  -- -------------------------------------------
  FUNCTION seats_left (p_course_id IN NUMBER) RETURN NUMBER IS
    v_max    courses.max_students%TYPE;
    v_active NUMBER;
  BEGIN
    SELECT max_students INTO v_max
      FROM courses WHERE course_id = p_course_id;
    SELECT COUNT(*) INTO v_active
      FROM enrollments
     WHERE course_id = p_course_id
       AND status = reg_constants_pkg.c_status_active;
    RETURN v_max - v_active;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
  END seats_left;

  -- -------------------------------------------
  -- seats_left v2: by course code, calls v1
  -- -------------------------------------------
  FUNCTION seats_left (p_course_code IN VARCHAR2) RETURN NUMBER IS
    v_id courses.course_id%TYPE;
  BEGIN
    SELECT course_id INTO v_id
      FROM courses WHERE course_code = p_course_code;
    RETURN seats_left(v_id);
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
  END seats_left;

  -- -------------------------------------------
  -- format_rwf: 1500000 -> 'RWF 1,500,000'
  -- -------------------------------------------
  FUNCTION format_rwf (p_amount IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    IF p_amount IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN 'RWF ' || TO_CHAR(p_amount, 'FM999,999,999,990');
  END format_rwf;

END reg_util_pkg;
/

-- ---------- Proof: every function inside one SELECT ----------
COLUMN name_v1    FORMAT A16
COLUMN name_v2    FORMAT A16
COLUMN grade      FORMAT A5
COLUMN course_fee FORMAT A14

SELECT e.enrollment_id,
       reg_util_pkg.student_name(e.student_id)              AS name_v1,
       reg_util_pkg.student_name(s.first_name, s.last_name) AS name_v2,
       e.score,
       reg_util_pkg.round_score(e.score)                    AS rounded,
       reg_util_pkg.letter_grade(e.score)                   AS grade,
       c.course_code,
       reg_util_pkg.seats_left(c.course_id)                 AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code)               AS seats_by_code,
       reg_util_pkg.format_rwf(c.credits * 150000)          AS course_fee
  FROM enrollments e
  JOIN students s ON s.student_id = e.student_id
  JOIN courses  c ON c.course_id  = e.course_id
 WHERE e.student_id BETWEEN 1001 AND 1005
 ORDER BY e.enrollment_id;