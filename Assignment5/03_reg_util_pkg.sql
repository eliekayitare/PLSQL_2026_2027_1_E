-- ==========================================
-- FILE: 03_reg_util_pkg.sql
-- ==========================================
CREATE OR REPLACE PACKAGE reg_util_pkg IS
  FUNCTION letter_grade(p_score NUMBER) RETURN VARCHAR2;
  FUNCTION round_score(p_score NUMBER) RETURN NUMBER;
  FUNCTION student_name(p_student_id NUMBER) RETURN VARCHAR2;
  FUNCTION student_name(p_first_name VARCHAR2, p_last_name VARCHAR2) RETURN VARCHAR2;
  FUNCTION seats_left(p_course_id NUMBER) RETURN NUMBER;
  FUNCTION seats_left(p_course_code VARCHAR2) RETURN NUMBER;
  FUNCTION format_rwf(p_amount NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg IS
  -- Purpose : R6 letter grade for a score; NULL score -> NULL
  FUNCTION letter_grade(p_score NUMBER) RETURN VARCHAR2 IS
  BEGIN
    IF p_score IS NULL THEN RETURN NULL; END IF;
    RETURN CASE
      WHEN p_score >= reg_constants_pkg.c_grade_a THEN 'A'
      WHEN p_score >= reg_constants_pkg.c_grade_b THEN 'B'
      WHEN p_score >= reg_constants_pkg.c_grade_c THEN 'C'
      WHEN p_score >= reg_constants_pkg.c_grade_d THEN 'D'
      ELSE 'F'
    END;
  END letter_grade;

  -- Purpose : R5 round to nearest 0.5
  FUNCTION round_score(p_score NUMBER) RETURN NUMBER IS
  BEGIN
    IF p_score IS NULL THEN RETURN NULL; END IF;
    RETURN ROUND(p_score / reg_constants_pkg.c_score_round_step) * reg_constants_pkg.c_score_round_step;
  END round_score;

  -- Purpose : full name by student id, or 'Unknown student'
  FUNCTION student_name(p_student_id NUMBER) RETURN VARCHAR2 IS
    v_name students.first_name%TYPE;
    v_last students.last_name%TYPE;
  BEGIN
    SELECT first_name, last_name INTO v_name, v_last
      FROM students WHERE student_id = p_student_id;
    RETURN TRIM(v_name || ' ' || v_last);
  EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'Unknown student';
  END student_name;

  -- Purpose : full name from two parts, trimmed, proper case
  FUNCTION student_name(p_first_name VARCHAR2, p_last_name VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN INITCAP(TRIM(p_first_name || ' ' || p_last_name));
  END student_name;

  -- Purpose : seats left by course id; NULL if course missing
  FUNCTION seats_left(p_course_id NUMBER) RETURN NUMBER IS
    v_max courses.max_students%TYPE;
    v_used NUMBER;
  BEGIN
    SELECT max_students INTO v_max FROM courses WHERE course_id = p_course_id;
    SELECT COUNT(*) INTO v_used FROM enrollments
     WHERE course_id = p_course_id AND status = reg_constants_pkg.c_status_active;
    RETURN v_max - v_used;
  EXCEPTION WHEN NO_DATA_FOUND THEN RETURN NULL;
  END seats_left;

  -- Purpose : seats left by course code; delegates to v1
  FUNCTION seats_left(p_course_code VARCHAR2) RETURN NUMBER IS
    v_course_id courses.course_id%TYPE;
  BEGIN
    SELECT course_id INTO v_course_id FROM courses WHERE course_code = p_course_code;
    RETURN seats_left(v_course_id);
  EXCEPTION WHEN NO_DATA_FOUND THEN RETURN NULL;
  END seats_left;

  -- Purpose : format an amount like 'RWF 1,500,000'
  FUNCTION format_rwf(p_amount NUMBER) RETURN VARCHAR2 IS
  BEGIN
    IF p_amount IS NULL THEN RETURN 'RWF 0'; END IF;
    RETURN 'RWF ' || TO_CHAR(p_amount, 'FM999G999G999G999G999');
  END format_rwf;
END reg_util_pkg;
/
SHOW ERRORS