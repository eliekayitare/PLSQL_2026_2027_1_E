-- PACKAGE: report_pkg
-- Purpose: Tuition calculations, student transcripts and course reports.
-- Public: tuition_for_student, tuition_for_credits, student_transcript, course_report.
-- Author: Mugabe Alexis | ID: 20251SEN154
CREATE OR REPLACE PACKAGE report_pkg IS
  FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER;
  FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER;
  PROCEDURE student_transcript(p_student_id IN NUMBER);
  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
END report_pkg;
/
CREATE OR REPLACE PACKAGE BODY report_pkg IS
  -- Public SQL function: tuition is based on active enrollments only (R10).
  FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER IS
  BEGIN RETURN NVL(p_credits,0)*reg_constants_pkg.c_tuition_per_credit; END;
  FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER IS v_credits NUMBER;
  BEGIN
    SELECT NVL(SUM(c.credits),0) INTO v_credits FROM enrollments e JOIN courses c ON c.course_id=e.course_id
    WHERE e.student_id=p_student_id AND e.status=reg_constants_pkg.c_enrollment_active;
    RETURN tuition_for_credits(v_credits);
  END;
  -- Public: prints all course rows and calculated totals for one student.
  PROCEDURE student_transcript(p_student_id IN NUMBER) IS v_gpa NUMBER; v_credits NUMBER:=0;
  BEGIN
    DBMS_OUTPUT.PUT_LINE('TRANSCRIPT: '||reg_util_pkg.student_name(p_student_id));
    FOR r IN (SELECT c.course_code,c.course_name,c.credits,e.score,e.grade
      FROM enrollments e JOIN courses c ON c.course_id=e.course_id
      WHERE e.student_id=p_student_id ORDER BY c.course_code) LOOP
      DBMS_OUTPUT.PUT_LINE(r.course_code||' | '||r.course_name||' | credits='||r.credits||' | score='||
        NVL(TO_CHAR(r.score),'Not graded')||' | grade='||NVL(r.grade,'-'));
      IF r.score IS NOT NULL THEN v_credits:=v_credits+NVL(r.credits,0); END IF;
    END LOOP;
    SELECT gpa INTO v_gpa FROM students WHERE student_id=p_student_id;
    SELECT NVL(SUM(c.credits),0) INTO v_credits FROM enrollments e JOIN courses c ON c.course_id=e.course_id
      WHERE e.student_id=p_student_id AND e.status=reg_constants_pkg.c_enrollment_active;
    DBMS_OUTPUT.PUT_LINE('GPA='||NVL(TO_CHAR(v_gpa),'N/A')||' | Active credits='||v_credits||
      ' | Tuition='||reg_util_pkg.format_rwf(tuition_for_credits(v_credits)));
  EXCEPTION WHEN NO_DATA_FOUND THEN DBMS_OUTPUT.PUT_LINE('Student not found');
  END;
  -- Public: explicit outer cursor and parameterized inner cursor; grades derived from scores.
  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
    CURSOR c_courses IS SELECT course_id,course_code,course_name FROM courses
      WHERE p_department IS NULL OR UPPER(department)=UPPER(p_department) ORDER BY course_code;
    CURSOR c_enroll(p_id NUMBER) IS SELECT score FROM enrollments WHERE course_id=p_id AND status=reg_constants_pkg.c_enrollment_active;
    v_id NUMBER; v_code VARCHAR2(30); v_name VARCHAR2(200); v_score NUMBER;
    a NUMBER; b NUMBER; c NUMBER; d NUMBER; f NUMBER; ungraded NUMBER;
  BEGIN
    DBMS_OUTPUT.PUT_LINE('COURSE REPORT: '||NVL(p_department,'ALL DEPARTMENTS'));
    OPEN c_courses;
    LOOP
      FETCH c_courses INTO v_id,v_code,v_name; EXIT WHEN c_courses%NOTFOUND;
      a:=0;b:=0;c:=0;d:=0;f:=0;ungraded:=0;
      OPEN c_enroll(v_id);
      LOOP
        FETCH c_enroll INTO v_score; EXIT WHEN c_enroll%NOTFOUND;
        IF v_score IS NULL THEN ungraded:=ungraded+1;
        ELSE CASE reg_util_pkg.letter_grade(v_score)
          WHEN 'A' THEN a:=a+1; WHEN 'B' THEN b:=b+1; WHEN 'C' THEN c:=c+1;
          WHEN 'D' THEN d:=d+1; WHEN 'F' THEN f:=f+1; END CASE;
        END IF;
      END LOOP;
      CLOSE c_enroll;
      DBMS_OUTPUT.PUT_LINE(v_code||' - '||v_name||' | seats left='||reg_util_pkg.seats_left(v_id)||
        ' | A='||a||' B='||b||' C='||c||' D='||d||' F='||f||' Ungraded='||ungraded);
    END LOOP;
    CLOSE c_courses;
  EXCEPTION WHEN OTHERS THEN IF c_courses%ISOPEN THEN CLOSE c_courses; END IF; RAISE;
  END;
END report_pkg;
/
PROMPT === TUITION COMPARISON: STUDENTS 1001-1010 ===
SELECT student_id,report_pkg.tuition_for_student(student_id) tuition_rwf
FROM students WHERE student_id BETWEEN 1001 AND 1010 ORDER BY student_id;
