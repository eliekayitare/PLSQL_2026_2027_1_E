-- ==========================================
-- FILE: 05_report_pkg.sql
-- ==========================================
CREATE OR REPLACE PACKAGE report_pkg IS
  FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER;
  FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER;
  PROCEDURE student_transcript(p_student_id IN NUMBER);
  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg IS
  -- Purpose : credits * rate (R10)
  FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN NVL(p_credits,0) * reg_constants_pkg.c_tuition_per_credit;
  END;

  -- Purpose : tuition for a student's Active enrollments
  FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER IS
    v_credits NUMBER;
  BEGIN
    SELECT NVL(SUM(c.credits),0) INTO v_credits
      FROM enrollments e JOIN courses c ON c.course_id = e.course_id
     WHERE e.student_id = p_student_id AND e.status = reg_constants_pkg.c_status_active;
    RETURN tuition_for_credits(v_credits);
  END;

  -- Purpose : print one line per course + totals
  PROCEDURE student_transcript(p_student_id IN NUMBER) IS
    v_gpa students.gpa%TYPE;
    v_credits NUMBER := 0;
  BEGIN
    DBMS_OUTPUT.PUT_LINE('Transcript for ' || reg_util_pkg.student_name(p_student_id));
    FOR r IN (SELECT c.course_code, c.course_name, c.credits, e.score, e.grade
                FROM enrollments e JOIN courses c ON c.course_id = e.course_id
               WHERE e.student_id = p_student_id AND e.status = reg_constants_pkg.c_status_active
               ORDER BY c.course_code) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.course_code,10) || ' ' || RPAD(r.course_name,25) || ' ' ||
        LPAD(r.credits,2) || 'cr  ' || RPAD(NVL(TO_CHAR(r.score),'Not graded'),12) || ' ' || NVL(r.grade,'-'));
      v_credits := v_credits + r.credits;
    END LOOP;
    SELECT NVL(gpa,0) INTO v_gpa FROM students WHERE student_id = p_student_id;
    DBMS_OUTPUT.PUT_LINE('GPA: ' || v_gpa || '  Credits: ' || v_credits || '  Tuition: ' || reg_util_pkg.format_rwf(tuition_for_credits(v_credits)));
  END;

  -- Purpose : report seats + grade distribution per course
  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
    v_course_id courses.course_id%TYPE;
    v_course_code courses.course_code%TYPE;
    v_course_name courses.course_name%TYPE;
    v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER; v_u NUMBER;
    CURSOR c_outer IS SELECT course_id, course_code, course_name FROM courses
      WHERE p_department IS NULL OR department = p_department ORDER BY course_code;
    CURSOR c_inner(p_id NUMBER) IS SELECT score FROM enrollments WHERE course_id = p_id AND status = reg_constants_pkg.c_status_active;
  BEGIN
    OPEN c_outer;
    LOOP
      FETCH c_outer INTO v_course_id, v_course_code, v_course_name;
      EXIT WHEN c_outer%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(v_course_code || ' - ' || v_course_name || ' | seats left: ' || reg_util_pkg.seats_left(v_course_id));
      
      v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_u := 0;
      FOR r IN c_inner(v_course_id) LOOP
        IF r.score IS NULL THEN v_u := v_u + 1;
        ELSE
          CASE reg_util_pkg.letter_grade(r.score)
            WHEN 'A' THEN v_a := v_a + 1;
            WHEN 'B' THEN v_b := v_b + 1;
            WHEN 'C' THEN v_c := v_c + 1;
            WHEN 'D' THEN v_d := v_d + 1;
            ELSE v_f := v_f + 1;
          END CASE;
        END IF;
      END LOOP;
      DBMS_OUTPUT.PUT_LINE('   A='||v_a||' B='||v_b||' C='||v_c||' D='||v_d||' F='||v_f||' Ungraded='||v_u);
    END LOOP;
    CLOSE c_outer;
  END course_report;
END report_pkg;
/
SHOW ERRORS