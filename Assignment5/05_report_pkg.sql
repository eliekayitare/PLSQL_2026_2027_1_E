-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition (R10) and printed reports
-- Public  : tuition_for_credits, tuition_for_student,
--           student_transcript, course_report
-- Author  : Marwan Essameldin | ID: 28860
-- ===========================================
CREATE OR REPLACE PACKAGE report_pkg AS
  FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER;
  FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER;
  PROCEDURE student_transcript(p_student_id IN NUMBER);
  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS

  -- tuition_for_credits: credits * rate constant (R10)
  FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  END tuition_for_credits;

  -- tuition_for_student: Active enrollments only; calls tuition_for_credits
  FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER IS
    v_credits NUMBER;
  BEGIN
    SELECT NVL(SUM(c.credits), 0) INTO v_credits
    FROM   enrollments e JOIN courses c ON c.course_id = e.course_id
    WHERE  e.student_id = p_student_id
    AND    e.status = reg_constants_pkg.c_enr_active;
    RETURN tuition_for_credits(v_credits);
  END tuition_for_student;

  -- student_transcript: cursor FOR loop, one line per course + totals
  PROCEDURE student_transcript(p_student_id IN NUMBER) IS
    v_credits NUMBER := 0;
    v_gpa     students.gpa%TYPE;
  BEGIN
    DBMS_OUTPUT.PUT_LINE('Transcript: ' || reg_util_pkg.student_name(p_student_id));
    FOR r IN (SELECT c.course_code, c.course_name, c.credits, e.score, e.status
              FROM   enrollments e JOIN courses c ON c.course_id = e.course_id
              WHERE  e.student_id = p_student_id
              ORDER BY c.course_code) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.course_code, 8) || RPAD(r.course_name, 30) ||
                           LPAD(r.credits, 3) || '  ' ||
                           RPAD(NVL(TO_CHAR(r.score), 'Not graded'), 11) ||
                           NVL(reg_util_pkg.letter_grade(r.score), '-'));
      IF r.status = reg_constants_pkg.c_enr_active THEN
        v_credits := v_credits + r.credits;
      END IF;
    END LOOP;
    SELECT gpa INTO v_gpa FROM students WHERE student_id = p_student_id;
    DBMS_OUTPUT.PUT_LINE('GPA: ' || TO_CHAR(v_gpa, 'FM0.00'));
    DBMS_OUTPUT.PUT_LINE('Total credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Tuition: ' ||
                         reg_util_pkg.format_rwf(tuition_for_credits(v_credits)));
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      DBMS_OUTPUT.PUT_LINE('Student not found: ' || p_student_id);
  END student_transcript;

  -- course_report: outer explicit cursor + inner parameterised cursor
  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
    CURSOR c_courses IS
      SELECT c.course_id, c.course_code, c.course_name
      FROM   courses c
      WHERE  p_department IS NULL OR UPPER(c.department) = UPPER(p_department)
      ORDER BY c.course_code;
    CURSOR c_enr(p_cid NUMBER) IS
      SELECT score FROM enrollments WHERE course_id = p_cid;
    v_course c_courses%ROWTYPE;
    v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER; v_ung NUMBER;
  BEGIN
    OPEN c_courses;
    LOOP
      FETCH c_courses INTO v_course;
      EXIT WHEN c_courses%NOTFOUND;
      v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_ung := 0;
      FOR e IN c_enr(v_course.course_id) LOOP
        CASE reg_util_pkg.letter_grade(e.score)
          WHEN 'A' THEN v_a := v_a + 1;
          WHEN 'B' THEN v_b := v_b + 1;
          WHEN 'C' THEN v_c := v_c + 1;
          WHEN 'D' THEN v_d := v_d + 1;
          WHEN 'F' THEN v_f := v_f + 1;
          ELSE v_ung := v_ung + 1;
        END CASE;
      END LOOP;
      DBMS_OUTPUT.PUT_LINE(RPAD(v_course.course_code, 8) || RPAD(v_course.course_name, 28) ||
         ' seats left: ' || reg_util_pkg.seats_left(v_course.course_id) ||
         ' | A=' || v_a || ' B=' || v_b || ' C=' || v_c || ' D=' || v_d ||
         ' F=' || v_f || ' ungraded=' || v_ung);
    END LOOP;
    CLOSE c_courses;
  END course_report;

END report_pkg;
/
SHOW ERRORS

-- 4.1 compare with Phase 0 baseline
SELECT s.student_id, reg_util_pkg.student_name(s.student_id) AS full_name,
       report_pkg.tuition_for_student(s.student_id) AS tuition,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(s.student_id)) AS tuition_text
FROM   students s
WHERE  s.student_id BETWEEN 1001 AND 1010
ORDER BY s.student_id;

-- 4.2 / 4.3 demo
SET SERVEROUTPUT ON SIZE UNLIMITED
EXEC report_pkg.student_transcript(1001)
EXEC report_pkg.course_report('Computer Science')
