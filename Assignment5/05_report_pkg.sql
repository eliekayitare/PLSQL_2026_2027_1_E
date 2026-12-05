-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition (R10), student transcript, course report
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report
-- Author  : Barahira Shimwa Organ | ID: 28993
-- ===========================================
CREATE OR REPLACE PACKAGE report_pkg IS
  FUNCTION  tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;
  FUNCTION  tuition_for_credits(p_credits    IN NUMBER) RETURN NUMBER;
  PROCEDURE student_transcript(p_student_id IN NUMBER);
  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg IS

  -- -------------------------------------------
  -- tuition_for_credits
  -- Purpose: credits * tuition rate
  -- Params : p_credits IN
  -- Rules  : R10
  -- -------------------------------------------
  FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  END tuition_for_credits;

  -- -------------------------------------------
  -- tuition_for_student
  -- Purpose: tuition over the student's Active enrollments
  -- Params : p_student_id IN
  -- Rules  : R10 (calls tuition_for_credits)
  -- -------------------------------------------
  FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
    v_credits NUMBER;
  BEGIN
    SELECT NVL(SUM(c.credits), 0) INTO v_credits
      FROM enrollments e
      JOIN courses c ON c.course_id = e.course_id
     WHERE e.student_id = p_student_id
       AND e.status = reg_constants_pkg.c_status_active;
    RETURN tuition_for_credits(v_credits);
  END tuition_for_student;

  -- -------------------------------------------
  -- student_transcript
  -- Purpose: one line per course, then GPA, credits and tuition
  -- Params : p_student_id IN
  -- Rules  : R6 (letter_grade), R10; cursor FOR loop; read-only
  -- -------------------------------------------
  PROCEDURE student_transcript(p_student_id IN NUMBER) IS
    v_gpa     students.gpa%TYPE;
    v_credits NUMBER := 0;
    v_lines   PLS_INTEGER := 0;
  BEGIN
    BEGIN
      SELECT gpa INTO v_gpa FROM students WHERE student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Student ' || p_student_id || ' not found');
        RETURN;
    END;

    DBMS_OUTPUT.PUT_LINE('===== TRANSCRIPT: '
      || reg_util_pkg.student_name(p_student_id)
      || ' (' || p_student_id || ') =====');

    FOR r IN (SELECT c.course_code, c.course_name, c.credits,
                     e.score, e.status
                FROM enrollments e
                JOIN courses c ON c.course_id = e.course_id
               WHERE e.student_id = p_student_id
               ORDER BY c.course_code)
    LOOP
      v_lines := v_lines + 1;
      IF r.status = reg_constants_pkg.c_status_active THEN
        v_credits := v_credits + r.credits;
      END IF;
      DBMS_OUTPUT.PUT_LINE(RPAD(r.course_code, 8)
        || RPAD(r.course_name, 32)
        || RPAD(r.credits || ' cr', 7)
        || RPAD(NVL(TO_CHAR(r.score), 'Not graded'), 12)
        || NVL(reg_util_pkg.letter_grade(r.score), '-'));
    END LOOP;

    IF v_lines = 0 THEN
      DBMS_OUTPUT.PUT_LINE('No enrollments');
    END IF;

    DBMS_OUTPUT.PUT_LINE('GPA: ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'n/a')
      || ' | Active credits: ' || v_credits
      || ' | Tuition: '
      || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
  END student_transcript;

  -- -------------------------------------------
  -- course_report
  -- Purpose: per course: seats left and grade distribution
  -- Params : p_department IN (NULL = all departments)
  -- Rules  : R3 (seats_left), R6 (letter_grade); explicit cursors
  -- -------------------------------------------
  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
    CURSOR c_courses IS
      SELECT course_id, course_code, course_name
        FROM courses
       WHERE p_department IS NULL OR department = p_department
       ORDER BY course_code;

    CURSOR c_enr (cp_course_id NUMBER) IS
      SELECT score FROM enrollments WHERE course_id = cp_course_id;

    v_course c_courses%ROWTYPE;
    v_score  enrollments.score%TYPE;
    v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;
    v_ungraded NUMBER;
    v_count    NUMBER := 0;
  BEGIN
    DBMS_OUTPUT.PUT_LINE('===== COURSE REPORT: '
      || NVL(p_department, 'ALL DEPARTMENTS') || ' =====');

    OPEN c_courses;
    LOOP
      FETCH c_courses INTO v_course;
      EXIT WHEN c_courses%NOTFOUND;
      v_count := v_count + 1;
      v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_ungraded := 0;

      OPEN c_enr(v_course.course_id);
      LOOP
        FETCH c_enr INTO v_score;
        EXIT WHEN c_enr%NOTFOUND;
        CASE reg_util_pkg.letter_grade(v_score)
          WHEN 'A' THEN v_a := v_a + 1;
          WHEN 'B' THEN v_b := v_b + 1;
          WHEN 'C' THEN v_c := v_c + 1;
          WHEN 'D' THEN v_d := v_d + 1;
          WHEN 'F' THEN v_f := v_f + 1;
          ELSE v_ungraded := v_ungraded + 1;      -- NULL score
        END CASE;
      END LOOP;
      CLOSE c_enr;

      DBMS_OUTPUT.PUT_LINE(RPAD(v_course.course_code, 8)
        || RPAD(v_course.course_name, 32)
        || 'Seats left: ' || reg_util_pkg.seats_left(v_course.course_id));
      DBMS_OUTPUT.PUT_LINE('        A=' || v_a || ' B=' || v_b || ' C=' || v_c
        || ' D=' || v_d || ' F=' || v_f || ' Ungraded=' || v_ungraded);
    END LOOP;
    CLOSE c_courses;

    IF v_count = 0 THEN
      DBMS_OUTPUT.PUT_LINE('No courses found for: ' || p_department);
    END IF;
  END course_report;

END report_pkg;
/

-- ---------- 4.1 tuition compared with the Phase 0 baseline ----------
PROMPT === Tuition: package vs SQL baseline ===
SELECT s.student_id,
       report_pkg.tuition_for_student(s.student_id) AS pkg_tuition,
       (SELECT NVL(SUM(c.credits), 0) * 150000
          FROM enrollments e JOIN courses c ON c.course_id = e.course_id
         WHERE e.student_id = s.student_id AND e.status = 'Active') AS baseline,
       CASE WHEN report_pkg.tuition_for_student(s.student_id) =
                 (SELECT NVL(SUM(c.credits), 0) * 150000
                    FROM enrollments e JOIN courses c ON c.course_id = e.course_id
                   WHERE e.student_id = s.student_id AND e.status = 'Active')
            THEN 'MATCH' ELSE 'DIFF' END AS check_result
  FROM students s
 WHERE s.student_id BETWEEN 1001 AND 1010
 ORDER BY s.student_id;

-- ---------- 4.2 and 4.3 ----------
SET SERVEROUTPUT ON
BEGIN
  report_pkg.student_transcript(1001);
  DBMS_OUTPUT.PUT_LINE('');
  report_pkg.course_report('Computer Science');
END;
/