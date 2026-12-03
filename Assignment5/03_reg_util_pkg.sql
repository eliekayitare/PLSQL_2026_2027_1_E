-- PACKAGE: reg_util_pkg | Shared read-only functions
-- Public: letter_grade, round_score, student_name, seats_left, format_rwf
-- Author: Ngarambe Owen Bruno | ID: 28038
CREATE OR REPLACE PACKAGE reg_util_pkg AS
  FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2;
  FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER;
  FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2;
  FUNCTION student_name(p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) RETURN VARCHAR2;
  FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER;
  FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER;
  FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/
CREATE OR REPLACE PACKAGE BODY reg_util_pkg AS
  -- Input score; returns its letter grade (R6).
  FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE WHEN p_score IS NULL THEN NULL
      WHEN p_score >= reg_constants_pkg.c_grade_a THEN 'A'
      WHEN p_score >= reg_constants_pkg.c_grade_b THEN 'B'
      WHEN p_score >= reg_constants_pkg.c_grade_c THEN 'C'
      WHEN p_score >= reg_constants_pkg.c_grade_d THEN 'D' ELSE 'F' END;
  END;
  -- Input score; returns a score rounded to the nearest step (R5).
  FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN ROUND(p_score / reg_constants_pkg.c_rounding_step) * reg_constants_pkg.c_rounding_step;
  END;
  -- Input first and last names; returns a properly cased name.
  FUNCTION student_name(p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN INITCAP(TRIM(p_first_name) || ' ' || TRIM(p_last_name));
  END;
  -- Input student ID; returns the name or Unknown student.
  FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS
    l_first students.first_name%TYPE;
    l_last students.last_name%TYPE;
  BEGIN
    SELECT first_name, last_name INTO l_first, l_last FROM students WHERE student_id = p_student_id;
    RETURN student_name(l_first, l_last);
  EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'Unknown student';
  END;
  -- Input course ID; returns available seats or NULL (R3).
  FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS
    l_capacity courses.max_students%TYPE;
    l_count NUMBER;
  BEGIN
    SELECT max_students INTO l_capacity FROM courses WHERE course_id = p_course_id;
    SELECT COUNT(*) INTO l_count FROM enrollments WHERE course_id = p_course_id
      AND status = reg_constants_pkg.c_enrollment_active;
    RETURN l_capacity - l_count;
  EXCEPTION WHEN NO_DATA_FOUND THEN RETURN NULL;
  END;
  -- Input course code; delegates to the ID version (R3).
  FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER IS
    l_id courses.course_id%TYPE;
  BEGIN
    SELECT course_id INTO l_id FROM courses WHERE course_code = p_course_code;
    RETURN seats_left(l_id);
  EXCEPTION WHEN NO_DATA_FOUND THEN RETURN NULL;
  END;
  -- Input amount; returns an RWF-formatted value (R10).
  FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN 'RWF ' || TO_CHAR(p_amount, 'FM999G999G999G999G990', 'NLS_NUMERIC_CHARACTERS=''.,''');
  END;
END reg_util_pkg;
/
-- Oracle selects overloads by the number and types of their arguments.
-- Two versions with identical NUMBER parameters cannot be distinguished.
SELECT reg_util_pkg.letter_grade(87.3) AS grade,
       reg_util_pkg.round_score(87.3) AS rounded_score,
       reg_util_pkg.student_name(s.student_id) AS student_name,
       reg_util_pkg.student_name(s.first_name, s.last_name) AS name_from_parts,
       reg_util_pkg.seats_left(c.course_id) AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code) AS seats_by_code,
       reg_util_pkg.format_rwf(c.credits) AS formatted_credits
FROM students s CROSS JOIN courses c
WHERE s.student_id = 1001 AND c.course_code = 'CS202';
