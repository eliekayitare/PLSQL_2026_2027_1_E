-- Assignment 5 
--Phase 4: report_pkg
-- ===================================================
-- PACKAGE : report_pkg
-- Purpose : tuition and printed reports (R10)
-- Public  : tuition_for_credits, tuition_for_student,
--           student_transcript, course_report
-- Author  : [kayitesi costah] | ID: [20251SEN112]
-- ===================================================
SET SERVEROUTPUT ON;
CREATE OR REPLACE PACKAGE BODY report_pkg AS
  -- 4.1 tuition_for_credits | p_credits | R10 | applies the rate constant
  FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  END tuition_for_credits;
  -- 4.1 tuition_for_student | p_student_id | R10 | Active enrollments only, calls tuition_for_credits
  FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
    v_credits NUMBER;
  BEGIN
    SELECT NVL(SUM(c.credits), 0) INTO v_credits
    FROM   enrollments e
    JOIN   courses c ON c.course_id = e.course_id
    WHERE  e.student_id = p_student_id
    AND    e.status = reg_constants_pkg.c_enrollment_active;
    RETURN tuition_for_credits(v_credits);
  END tuition_for_student;
  -- 4.2 student_transcript | p_student_id | cursor FOR loop, one line per course, then totals
  PROCEDURE student_transcript(p_student_id IN NUMBER) IS
    CURSOR c_enr(p_id NUMBER) IS
      SELECT c.course_code, c.course_name, c.credits, e.score, e.grade
      FROM   enrollments e
      JOIN   courses c ON c.course_id = e.course_id
      WHERE  e.student_id = p_id
      ORDER  BY c.course_code;
    v_gpa     students.gpa%TYPE;
    v_credits NUMBER;
  BEGIN
    SELECT gpa INTO v_gpa FROM students WHERE student_id = p_student_id;
    DBMS_OUTPUT.PUT_LINE('Transcript: ' || reg_util_pkg.student_name(p_student_id));
    FOR r IN c_enr(p_student_id) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.course_code, 8) || ' | ' || RPAD(r.course_name, 30)
        || ' | ' || r.credits || ' cr | ' || NVL(TO_CHAR(r.score), 'Not graded')
        || ' | ' || NVL(r.grade, '-'));
    END LOOP;
    SELECT NVL(SUM(c.credits), 0) INTO v_credits
    FROM   enrollments e
    JOIN   courses c ON c.course_id = e.course_id
    WHERE  e.student_id = p_student_id
    AND    e.status = reg_constants_pkg.c_enrollment_active;
    DBMS_OUTPUT.PUT_LINE('GPA: ' || v_gpa || ' | Credits: ' || v_credits
      || ' | Tuition: ' || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      DBMS_OUTPUT.PUT_LINE('Student ' || p_student_id || ' not found');
  END student_transcript;
  -- 4.3 course_report | p_department (NULL = all) | explicit outer cursor, inner cursor with a parameter
  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
    CURSOR c_courses IS
      SELECT c.course_id, c.course_code, c.course_name
      FROM   courses c
      WHERE  p_department IS NULL
      OR     UPPER(c.department) = UPPER(TRIM(p_department))
      ORDER  BY c.course_code;
    CURSOR c_enr(p_course_id NUMBER) IS
      SELECT score FROM enrollments WHERE course_id = p_course_id;
    r_course   c_courses%ROWTYPE;
    v_grade    VARCHAR2(2);
    v_a        PLS_INTEGER;
    v_b        PLS_INTEGER;
    v_c        PLS_INTEGER;
    v_d        PLS_INTEGER;
    v_f        PLS_INTEGER;
    v_ungraded PLS_INTEGER;
  BEGIN
    OPEN c_courses;
    LOOP
      FETCH c_courses INTO r_course;
      EXIT WHEN c_courses%NOTFOUND;
      v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_ungraded := 0;
      FOR r_enr IN c_enr(r_course.course_id) LOOP
        v_grade := reg_util_pkg.letter_grade(r_enr.score);
        IF v_grade IS NULL THEN v_ungraded := v_ungraded + 1;
        ELSIF v_grade = 'A' THEN v_a := v_a + 1;
        ELSIF v_grade = 'B' THEN v_b := v_b + 1;
        ELSIF v_grade = 'C' THEN v_c := v_c + 1;
        ELSIF v_grade = 'D' THEN v_d := v_d + 1;
        ELSE v_f := v_f + 1;
        END IF;
      END LOOP;
      DBMS_OUTPUT.PUT_LINE(RPAD(r_course.course_code, 8) || ' | ' || RPAD(r_course.course_name, 30)
        || ' | seats left ' || reg_util_pkg.seats_left(r_course.course_id)
        || ' | A=' || v_a || ' B=' || v_b || ' C=' || v_c || ' D=' || v_d || ' F=' || v_f
        || ' ungraded=' || v_ungraded);
    END LOOP;
    CLOSE c_courses;
  END course_report;
END report_pkg;
/
SHOW ERRORS

-- ------------------------------------------------------------
-- Tests (run after the two packages show no errors)
-- ------------------------------------------------------------
-- 4.1 tuition for students 1001 to 1010: compare with the Phase 0 tuition baseline
SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id)      AS student_name,
       report_pkg.tuition_for_student(s.student_id) AS tuition
FROM   students s
WHERE  s.student_id BETWEEN 1001 AND 1010
ORDER  BY s.student_id;

-- 4.2 transcript
BEGIN
  report_pkg.student_transcript(1001);
END;
/

-- 4.3 course report for Computer Science (compare with the Phase 0 grade distribution query)
BEGIN
  report_pkg.course_report('Computer Science');
END;
/

-- 4.3 all departments
BEGIN
  report_pkg.course_report;
END;
/

-- Status check: every row must be VALID and the error list below it must be empty
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
ORDER  BY object_name, object_type;

SELECT name, type, line, position, text
FROM   user_errors
WHERE  name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
ORDER  BY name, type, sequence;
