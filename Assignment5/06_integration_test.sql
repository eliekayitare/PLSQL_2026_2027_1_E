-- ===============================================================
-- PACKAGE : report_pkg
-- Purpose : tuition (R10), student transcript and course report
-- Public  : tuition_for_credits, tuition_for_student,
--           student_transcript, course_report
-- Author  : Munyemana Umuhoza Delice Christella | ID: 28208
-- ================================================================
CREATE OR REPLACE PACKAGE report_pkg AS

  FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER;

  FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER;

  PROCEDURE student_transcript (p_student_id IN NUMBER);

  PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL);

END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS

  -- ------------------------------------------------------------------
  -- tuition_for_credits
  -- Purpose : tuition for a number of credits
  -- Params  : p_credits (IN NUMBER)
  -- Rules   : R10 (rate from reg_constants_pkg); NULL counts as 0
  -- ------------------------------------------------------------------
  FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  END tuition_for_credits;

  -- --------------------------------------------------------------------
  -- tuition_for_student
  -- Purpose : tuition of a student over the Active enrollments
  -- Params  : p_student_id (IN NUMBER)
  -- Rules   : R10; calls tuition_for_credits; 0 if no enrollments
  -- --------------------------------------------------------------------
  FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER IS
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

  -- --------------------------------------------------------------------
  -- student_transcript
  -- Purpose : print one line per course, then GPA, credits, tuition
  -- Params  : p_student_id (IN NUMBER)
  -- Rules   : R6 (grade), R10 (tuition); cursor FOR loop
  -- --------------------------------------------------------------------
  PROCEDURE student_transcript (p_student_id IN NUMBER) IS
    v_name      VARCHAR2(101);
    v_gpa       students.gpa%TYPE;
    v_credits   NUMBER := 0;
    v_score_txt VARCHAR2(12);
    v_grade_txt VARCHAR2(2);
  BEGIN
    v_name := reg_util_pkg.student_name(p_student_id);
    IF v_name = 'Unknown student' THEN
      DBMS_OUTPUT.PUT_LINE('Transcript: student ' || p_student_id || ' not found');
      RETURN;
    END IF;

    SELECT gpa INTO v_gpa FROM students WHERE student_id = p_student_id;

    DBMS_OUTPUT.PUT_LINE('=== Transcript: ' || v_name || ' (ID ' || p_student_id || ') ===');
    DBMS_OUTPUT.PUT_LINE(RPAD('Code', 9) || RPAD('Course', 30)
                         || RPAD('Cr', 4) || RPAD('Score', 12) || 'Grade');

    FOR r IN (SELECT c.course_code, c.course_name, c.credits,
                     e.score, e.status
              FROM   enrollments e
              JOIN   courses c ON c.course_id = e.course_id
              WHERE  e.student_id = p_student_id
              ORDER BY c.course_code) LOOP

      IF r.score IS NULL THEN
        v_score_txt := 'Not graded';
        v_grade_txt := '-';
      ELSE
        v_score_txt := RTRIM(TO_CHAR(r.score, 'FM990.9'), '.');
        v_grade_txt := reg_util_pkg.letter_grade(r.score);
      END IF;

      IF r.status = reg_constants_pkg.c_enroll_active THEN
        v_credits := v_credits + NVL(r.credits, 0);
      END IF;

      DBMS_OUTPUT.PUT_LINE(RPAD(r.course_code, 9)
                           || RPAD(SUBSTR(r.course_name, 1, 28), 30)
                           || RPAD(NVL(TO_CHAR(r.credits), '-'), 4)
                           || RPAD(v_score_txt, 12) || v_grade_txt);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('GPA          : ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'n/a'));
    DBMS_OUTPUT.PUT_LINE('Total credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Tuition      : '
                         || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
  END student_transcript;

  -- -----------------------------------------------------------------------
  -- course_report
  -- Purpose : per course: seats left and grade distribution
  -- Params  : p_department (IN VARCHAR2, NULL = all departments)
  -- Rules   : R3 (seats), R6 (grades via reg_util_pkg.letter_grade);
  --           outer cursor OPEN/FETCH/CLOSE, inner cursor with parameter
  -- ----------------------------------------------------------------------
  PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL) IS
    CURSOR c_courses IS
      SELECT course_id, course_code, course_name, department
      FROM   courses
      WHERE  p_department IS NULL
         OR  UPPER(department) = UPPER(TRIM(p_department))
      ORDER BY department, course_code;

    CURSOR c_enr (pc_course_id NUMBER) IS
      SELECT score
      FROM   enrollments
      WHERE  course_id = pc_course_id;

    v_course    c_courses%ROWTYPE;
    v_grade     VARCHAR2(2);
    v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER; v_ung NUMBER;
    v_last_dept courses.department%TYPE;
    v_found     NUMBER := 0;
  BEGIN
    OPEN c_courses;
    LOOP
      FETCH c_courses INTO v_course;
      EXIT WHEN c_courses%NOTFOUND;
      v_found := v_found + 1;

      v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_ung := 0;

      IF v_last_dept IS NULL OR v_last_dept <> v_course.department THEN
        DBMS_OUTPUT.PUT_LINE('=== Department: ' || v_course.department || ' ===');
        v_last_dept := v_course.department;
      END IF;

      FOR r IN c_enr(v_course.course_id) LOOP
        v_grade := reg_util_pkg.letter_grade(r.score);
        IF    v_grade IS NULL THEN v_ung := v_ung + 1;
        ELSIF v_grade = 'A'   THEN v_a   := v_a + 1;
        ELSIF v_grade = 'B'   THEN v_b   := v_b + 1;
        ELSIF v_grade = 'C'   THEN v_c   := v_c + 1;
        ELSIF v_grade = 'D'   THEN v_d   := v_d + 1;
        ELSE                       v_f   := v_f + 1;
        END IF;
      END LOOP;

      DBMS_OUTPUT.PUT_LINE(RPAD(v_course.course_code, 9)
                           || RPAD(SUBSTR(v_course.course_name, 1, 28), 30)
                           || 'Seats left: '
                           || RPAD(NVL(TO_CHAR(reg_util_pkg.seats_left(v_course.course_id)), 'n/a'), 5)
                           || 'A=' || v_a || ' B=' || v_b || ' C=' || v_c
                           || ' D=' || v_d || ' F=' || v_f
                           || ' Ungraded=' || v_ung);
    END LOOP;
    CLOSE c_courses;

    IF v_found = 0 THEN
      DBMS_OUTPUT.PUT_LINE('No courses found for department: ' || p_department);
    END IF;
  END course_report;

END report_pkg;
/

SHOW ERRORS PACKAGE report_pkg
SHOW ERRORS PACKAGE BODY report_pkg

SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id)       AS full_name,
       report_pkg.tuition_for_student(s.student_id)  AS tuition_pkg,
       (SELECT NVL(SUM(c.credits), 0) * 150000
        FROM   enrollments e JOIN courses c ON c.course_id = e.course_id
        WHERE  e.student_id = s.student_id
        AND    e.status = 'Active')                  AS tuition_baseline,
       CASE WHEN report_pkg.tuition_for_student(s.student_id) =
                 (SELECT NVL(SUM(c.credits), 0) * 150000
                  FROM   enrollments e JOIN courses c ON c.course_id = e.course_id
                  WHERE  e.student_id = s.student_id
                  AND    e.status = 'Active')
            THEN 'MATCH' ELSE 'DIFFERENT' END        AS check_result
FROM   students s
WHERE  s.student_id BETWEEN 1001 AND 1010
ORDER BY s.student_id;

SET SERVEROUTPUT ON
BEGIN
  report_pkg.student_transcript(1001);
  DBMS_OUTPUT.PUT_LINE(' ');
  report_pkg.course_report('Computer Science');
END;
/
-- P14: can_enroll is private, so it cannot be called from outside.
-- The call below gives PLS-00302, so it is commented out and the script runs cleanly.
-- DECLARE
--   v_result VARCHAR2(30);
-- BEGIN
--   v_result := registrar_pkg.can_enroll(1010, 103);
-- END;
-- /
