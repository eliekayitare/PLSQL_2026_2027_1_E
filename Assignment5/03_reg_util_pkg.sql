-- PACKAGE: reg_util_pkg
-- Purpose: Read-only shared functions; all functions are SQL-callable.
-- Public: letter_grade, round_score, student_name (2 overloads), seats_left (2 overloads), format_rwf.
-- Author: Mugabe Alexis | ID: 20251SEN154
CREATE OR REPLACE PACKAGE reg_util_pkg IS
  FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2;
  FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER;
  FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2;
  FUNCTION student_name(p_first_name IN VARCHAR2,p_last_name IN VARCHAR2) RETURN VARCHAR2;
  FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER;
  FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER;
  FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/
CREATE OR REPLACE PACKAGE BODY reg_util_pkg IS
  FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    IF p_score IS NULL THEN RETURN NULL;
    ELSIF p_score>=reg_constants_pkg.c_grade_a THEN RETURN 'A';
    ELSIF p_score>=reg_constants_pkg.c_grade_b THEN RETURN 'B';
    ELSIF p_score>=reg_constants_pkg.c_grade_c THEN RETURN 'C';
    ELSIF p_score>=reg_constants_pkg.c_grade_d THEN RETURN 'D';
    ELSE RETURN 'F'; END IF;
  END;
  FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
  BEGIN
    IF p_score IS NULL THEN RETURN NULL; END IF;
    RETURN ROUND(p_score/reg_constants_pkg.c_round_step)*reg_constants_pkg.c_round_step;
  END;
  FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS v_name VARCHAR2(250);
  BEGIN
    SELECT TRIM(first_name||' '||last_name) INTO v_name FROM students WHERE student_id=p_student_id;
    RETURN v_name;
  EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'Unknown student'; END;
  FUNCTION student_name(p_first_name IN VARCHAR2,p_last_name IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN RETURN INITCAP(TRIM(NVL(p_first_name,'')||' '||NVL(p_last_name,''))); END;
  FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS v_max NUMBER; v_used NUMBER;
  BEGIN
    SELECT max_students INTO v_max FROM courses WHERE course_id=p_course_id;
    SELECT COUNT(*) INTO v_used FROM enrollments WHERE course_id=p_course_id AND status=reg_constants_pkg.c_enrollment_active;
    RETURN v_max-v_used;
  EXCEPTION WHEN NO_DATA_FOUND THEN RETURN NULL; END;
  FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER IS v_id NUMBER;
  BEGIN SELECT course_id INTO v_id FROM courses WHERE UPPER(course_code)=UPPER(TRIM(p_course_code));
    RETURN seats_left(v_id);
  EXCEPTION WHEN NO_DATA_FOUND THEN RETURN NULL; END;
  FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
  BEGIN RETURN 'RWF '||TO_CHAR(NVL(p_amount,0),'FM999G999G999G990'); END;
END reg_util_pkg;
/
-- Overload resolution uses parameter datatype and arity. Two one-argument NUMBER overloads
-- would be indistinguishable to Oracle; VARCHAR2 versus NUMBER (or different arity) disambiguates.
PROMPT === SQL-CALLABLE FUNCTION CHECK ===
SELECT student_id,reg_util_pkg.student_name(student_id) student,
       reg_util_pkg.seats_left(course_id) seats,
       reg_util_pkg.letter_grade(score) grade,
       reg_util_pkg.round_score(score) rounded_score
FROM students CROSS JOIN (SELECT course_id FROM courses WHERE ROWNUM=1)
LEFT JOIN enrollments e ON e.student_id=students.student_id AND e.course_id=(SELECT course_id FROM courses WHERE ROWNUM=1)
WHERE ROWNUM<=10;
