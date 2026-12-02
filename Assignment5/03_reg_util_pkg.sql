-- ===========================================
-- PACKAGE : reg_util_pkg
-- Purpose : shared read-only helper functions (R5, R6), usable in SQL
-- Public  : letter_grade, round_score,
--           student_name (2 versions), seats_left (2 versions),
--           format_rwf
-- Author  : Keza Uluat Kendra | ID: 29083
-- ===========================================
-- Overloading note:
-- Oracle picks the version of student_name or seats_left by comparing
-- the number, order and datatype family of the actual parameters with
-- each version's formal parameters. student_name(NUMBER) has one
-- parameter, student_name(VARCHAR2, VARCHAR2) has two, so the call is
-- never ambiguous. seats_left(NUMBER) and seats_left(VARCHAR2) both
-- take one parameter but of different datatype families, so 103 runs
-- version 1 and 'CS202' runs version 2.
-- Two versions that both take a single NUMBER parameter (even with
-- different parameter names) would not work: the call
-- seats_left(103) would match both, and Oracle raises PLS-00307
-- (too many declarations match this call).
-- ===========================================
CREATE OR REPLACE PACKAGE reg_util_pkg IS
  FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2;
  FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER;
  FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2;
  FUNCTION student_name(p_first_name IN VARCHAR2,
                        p_last_name  IN VARCHAR2) RETURN VARCHAR2;
  FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER;
  FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER;
  FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/

CREATE OR REPLACE PACKAGE BODY reg_util_pkg IS

  -- -------------------------------------------
  -- letter_grade
  -- Purpose : convert a score to a letter grade
  -- Params  : p_score - the numeric score
  -- Rules   : R6 (NULL score returns NULL)
  -- -------------------------------------------
  FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    IF p_score IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN CASE
             WHEN p_score >= reg_constants_pkg.c_grade_a THEN 'A'
             WHEN p_score >= reg_constants_pkg.c_grade_b THEN 'B'
             WHEN p_score >= reg_constants_pkg.c_grade_c THEN 'C'
             WHEN p_score >= reg_constants_pkg.c_grade_d THEN 'D'
             ELSE 'F'
           END;
  END letter_grade;

  -- -------------------------------------------
  -- round_score
  -- Purpose : round a score to the nearest step
  -- Params  : p_score - the raw score
  -- Rules   : R5 (nearest 0.5)
  -- -------------------------------------------
  FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN ROUND(p_score / reg_constants_pkg.c_score_step) * reg_constants_pkg.c_score_step;
  END round_score;

  -- -------------------------------------------
  -- student_name (version 1)
  -- Purpose : full name of a student from STUDENTS
  -- Params  : p_student_id - student to look up
  -- Rules   : returns 'Unknown student' when not found
  -- -------------------------------------------
  FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS
    v_first students.first_name%TYPE;
    v_last  students.last_name%TYPE;
  BEGIN
    SELECT first_name, last_name
    INTO v_first, v_last
    FROM students
    WHERE student_id = p_student_id;
    RETURN student_name(v_first, v_last);
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'Unknown student';
  END student_name;

  -- -------------------------------------------
  -- student_name (version 2)
  -- Purpose : build a clean full name from two parts
  -- Params  : p_first_name, p_last_name
  -- Rules   : trimmed and in proper case
  -- -------------------------------------------
  FUNCTION student_name(p_first_name IN VARCHAR2,
                        p_last_name  IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN TRIM(INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name)));
  END student_name;

  -- -------------------------------------------
  -- seats_left (version 1)
  -- Purpose : free seats in a course
  -- Params  : p_course_id - course to check
  -- Rules   : R3 (max_students minus Active enrollments),
  --           NULL when the course does not exist
  -- -------------------------------------------
  FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS
    v_max    courses.max_students%TYPE;
    v_active NUMBER;
  BEGIN
    SELECT max_students INTO v_max
    FROM courses
    WHERE course_id = p_course_id;

    SELECT COUNT(*) INTO v_active
    FROM enrollments
    WHERE course_id = p_course_id
      AND status = reg_constants_pkg.c_status_active;

    RETURN v_max - v_active;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END seats_left;

  -- -------------------------------------------
  -- seats_left (version 2)
  -- Purpose : free seats in a course found by its code
  -- Params  : p_course_code - e.g. 'CS202'
  -- Rules   : R3, calls version 1 for the calculation
  -- -------------------------------------------
  FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER IS
    v_course_id courses.course_id%TYPE;
  BEGIN
    SELECT course_id INTO v_course_id
    FROM courses
    WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));
    RETURN seats_left(v_course_id);
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END seats_left;

  -- -------------------------------------------
  -- format_rwf
  -- Purpose : format an amount as Rwandan francs
  -- Params  : p_amount - the amount
  -- Rules   : output like 'RWF 1,500,000'
  -- -------------------------------------------
  FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN reg_constants_pkg.c_currency || ' ' ||
           TRIM(TO_CHAR(NVL(p_amount, 0), 'FM999G999G999G990', 'NLS_NUMERIC_CHARACTERS=''.,'''));
  END format_rwf;

END reg_util_pkg;
/

SHOW ERRORS PACKAGE BODY reg_util_pkg

PROMPT ===== Proof: every reg_util_pkg function called inside one SELECT =====
SELECT e.enrollment_id,
       e.score,
       reg_util_pkg.round_score(e.score)                        AS rounded,
       reg_util_pkg.letter_grade(e.score)                       AS grade,
       reg_util_pkg.student_name(e.student_id)                  AS name_by_id,
       reg_util_pkg.student_name(s.first_name, s.last_name)     AS name_by_parts,
       c.course_code,
       reg_util_pkg.seats_left(c.course_id)                     AS seats_by_id,
       reg_util_pkg.seats_left(c.course_code)                   AS seats_by_code,
       reg_util_pkg.format_rwf(c.credits * 150000)              AS course_fee
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
JOIN courses  c ON c.course_id  = e.course_id
WHERE ROWNUM <= 10
ORDER BY e.enrollment_id;

SELECT reg_util_pkg.student_name(99999)            AS unknown_student,
       reg_util_pkg.student_name('  aLICE ', 'uWASE ') AS cleaned_name,
       reg_util_pkg.seats_left(99999)              AS no_course_id,
       reg_util_pkg.seats_left('XX999')            AS no_course_code,
       reg_util_pkg.letter_grade(NULL)             AS null_grade,
       reg_util_pkg.round_score(87.3)              AS round_87_3
FROM dual;
