-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition (R10) and printed reports
-- Public  : tuition_for_credits, tuition_for_student,
--           student_transcript, course_report
-- Author  : Keza Edwina | ID: 28073
-- ===========================================
SET SERVEROUTPUT ON
CREATE OR REPLACE PACKAGE report_pkg AS
  FUNCTION tuition_for_credits (p_credits NUMBER) RETURN NUMBER;
  FUNCTION tuition_for_student (p_student_id NUMBER) RETURN NUMBER;
  PROCEDURE student_transcript (p_student_id IN NUMBER);
  PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL);
END report_pkg;
/
SHOW ERRORS

CREATE OR REPLACE PACKAGE BODY report_pkg AS

  -- tuition_for_credits: purpose: credits * rate | param: p_credits | rule: R10
  FUNCTION tuition_for_credits (p_credits NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  END tuition_for_credits;

  -- tuition_for_student: purpose: tuition over Active enrollments | rule: R10
  -- Reads data only, so it can be used in SELECT. Calls tuition_for_credits.
  FUNCTION tuition_for_student (p_student_id NUMBER) RETURN NUMBER IS
    v_credits NUMBER;
  BEGIN
    SELECT NVL(SUM(c.credits), 0)
    INTO   v_credits
    FROM   enrollments e
    JOIN   courses c ON c.course_id = e.course_id
    WHERE  e.student_id = p_student_id
    AND    e.status     = reg_constants_pkg.c_enroll_active;
    RETURN tuition_for_credits(v_credits);
  END tuition_for_student;

  -- student_transcript: purpose: one line per course, then GPA/credits/tuition
  -- param: p_student_id | cursor FOR loop
  PROCEDURE student_transcript (p_student_id IN NUMBER) IS
    v_gpa     students.gpa%TYPE;
    v_credits NUMBER;
    v_found   NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_found FROM students WHERE student_id = p_student_id;
    IF v_found = 0 THEN
      DBMS_OUTPUT.PUT_LINE('Transcript: ' || reg_util_pkg.student_name(p_student_id));
      RETURN;
    END IF;

    DBMS_OUTPUT.PUT_LINE('=== Transcript: ' || reg_util_pkg.student_name(p_student_id)
                         || ' (ID ' || p_student_id || ') ===');

    FOR r IN (SELECT c.course_code, c.course_name, c.credits, e.score
              FROM   enrollments e
              JOIN   courses c ON c.course_id = e.course_id
              WHERE  e.student_id = p_student_id
              ORDER  BY c.course_code) LOOP
      DBMS_OUTPUT.PUT_LINE(
           RPAD(r.course_code, 9)
        || RPAD(r.course_name, 32)
        || LPAD(r.credits, 3) || ' cr  '
        || RPAD(NVL(TO_CHAR(r.score, 'FM990.0'), 'Not graded'), 11)
        || NVL(reg_util_pkg.letter_grade(r.score), '-'));
    END LOOP;

    SELECT gpa INTO v_gpa FROM students WHERE student_id = p_student_id;
    SELECT NVL(SUM(c.credits), 0) INTO v_credits
    FROM   enrollments e JOIN courses c ON c.course_id = e.course_id
    WHERE  e.student_id = p_student_id
    AND    e.status     = reg_constants_pkg.c_enroll_active;

    DBMS_OUTPUT.PUT_LINE('GPA           : ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'n/a'));
    DBMS_OUTPUT.PUT_LINE('Total credits : ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Tuition       : ' || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
  END student_transcript;

  -- course_report: purpose: seats left and grade distribution per course
  -- param: p_department (NULL = all) | explicit outer cursor + inner cursor with parameter
  PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL) IS
    CURSOR c_courses (cp_dept VARCHAR2) IS
      SELECT c.course_id, c.course_code, c.course_name
      FROM   courses c
      WHERE  cp_dept IS NULL OR UPPER(c.department) = UPPER(cp_dept)
      ORDER  BY c.course_code;

    CURSOR c_enr (cp_course_id NUMBER) IS
      SELECT score FROM enrollments WHERE course_id = cp_course_id;

    v_course c_courses%ROWTYPE;
    v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER; v_ung NUMBER;
  BEGIN
    DBMS_OUTPUT.PUT_LINE('=== Course report: ' || NVL(p_department, 'All departments') || ' ===');
    OPEN c_courses(p_department);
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

      DBMS_OUTPUT.PUT_LINE(RPAD(v_course.course_code, 9) || RPAD(v_course.course_name, 32)
        || 'Seats left: ' || reg_util_pkg.seats_left(v_course.course_id));
      DBMS_OUTPUT.PUT_LINE('   A=' || v_a || ' B=' || v_b || ' C=' || v_c
        || ' D=' || v_d || ' F=' || v_f || ' Ungraded=' || v_ung);
    END LOOP;
    CLOSE c_courses;
  END course_report;

END report_pkg;
/
SHOW ERRORS

-- ---------- Compare with the Phase 0 tuition baseline ----------
SET LINESIZE 200
SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id)                    AS full_name,
       report_pkg.tuition_for_student(s.student_id)               AS tuition
FROM   students s
WHERE  s.student_id BETWEEN 1001 AND 1010
ORDER  BY s.student_id;

-- ---------- Demonstrations (take screenshots of these) ----------
SET SERVEROUTPUT ON SIZE UNLIMITED
EXEC report_pkg.student_transcript(1001);
EXEC report_pkg.course_report('Computer Science');
