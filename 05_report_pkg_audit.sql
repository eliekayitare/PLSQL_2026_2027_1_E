-- ============================================================
-- SCRIPT  : 05_report_pkg_audit.sql
-- Phase   : 4 (Audit report in report_pkg)
-- Purpose : Re-create report_pkg (Assignment 5) with the new
--           procedure audit_report
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================================

CREATE OR REPLACE PACKAGE report_pkg AS

  FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;

  FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;

  PROCEDURE student_transcript(p_student_id IN NUMBER);

  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);

  -- New in Assignment 6 (Phase 4)
  PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));

END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS

  -- ------------------------------------------------------------
  -- tuition_for_credits
  -- Purpose : credits multiplied by the tuition rate
  -- Params  : p_credits (IN NUMBER)
  -- Rules   : R10 (rate comes from reg_constants_pkg); no DML
  -- ------------------------------------------------------------
  FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  END tuition_for_credits;

  -- ------------------------------------------------------------
  -- tuition_for_student
  -- Purpose : tuition of a student over his Active enrollments
  -- Params  : p_student_id (IN NUMBER)
  -- Rules   : R10; returns 0 when there are no enrollments; no DML
  -- ------------------------------------------------------------
  FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
    v_credits NUMBER;
  BEGIN
    SELECT NVL(SUM(c.credits), 0)
    INTO   v_credits
    FROM   enrollments e
    JOIN   courses c ON c.course_id = e.course_id
    WHERE  e.student_id = p_student_id
    AND    e.status     = reg_constants_pkg.c_enrollment_active;

    RETURN tuition_for_credits(v_credits);
  END tuition_for_student;

  -- ------------------------------------------------------------
  -- student_transcript
  -- Purpose : print one line per course, then GPA, total credits
  --           and tuition
  -- Params  : p_student_id (IN NUMBER)
  -- Rules   : cursor FOR loop; R6 letter grade; R10 tuition
  -- ------------------------------------------------------------
  PROCEDURE student_transcript(p_student_id IN NUMBER) IS
    v_gpa     students.gpa%TYPE;
    v_credits NUMBER := 0;
  BEGIN
    BEGIN
      SELECT gpa INTO v_gpa
      FROM   students WHERE student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Student ' || p_student_id || ' not found');
        RETURN;
    END;

    DBMS_OUTPUT.PUT_LINE('Transcript: ' ||
                         reg_util_pkg.student_name(p_student_id) ||
                         ' (ID ' || p_student_id || ')');
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 70, '-'));

    FOR r IN (SELECT c.course_code, c.course_name, c.credits,
                     e.score, e.status
              FROM   enrollments e
              JOIN   courses c ON c.course_id = e.course_id
              WHERE  e.student_id = p_student_id
              ORDER BY c.course_code) LOOP

      DBMS_OUTPUT.PUT_LINE(
        RPAD(r.course_code, 8) ||
        RPAD(r.course_name, 32) ||
        RPAD(TO_CHAR(r.credits) || ' cr', 7) ||
        RPAD(NVL(TO_CHAR(r.score, 'FM990.0'), 'Not graded'), 12) ||
        NVL(reg_util_pkg.letter_grade(r.score), '-'));

      IF r.status = reg_constants_pkg.c_enrollment_active THEN
        v_credits := v_credits + NVL(r.credits, 0);
      END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(RPAD('-', 70, '-'));
    DBMS_OUTPUT.PUT_LINE('GPA           : ' ||
                         NVL(TO_CHAR(v_gpa, 'FM0.00'), 'n/a'));
    DBMS_OUTPUT.PUT_LINE('Total credits : ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Tuition       : ' ||
                         reg_util_pkg.format_rwf(tuition_for_credits(v_credits)));
  END student_transcript;

  -- ------------------------------------------------------------
  -- course_report
  -- Purpose : for each course of a department (all when NULL) print
  --           seats left and the grade distribution
  -- Params  : p_department (IN VARCHAR2 DEFAULT NULL)
  -- Rules   : explicit outer cursor (OPEN, FETCH, CLOSE), inner cursor
  --           with a parameter; grades from reg_util_pkg.letter_grade
  -- ------------------------------------------------------------
  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
    CURSOR c_courses IS
      SELECT course_id, course_code, course_name
      FROM   courses
      WHERE  p_department IS NULL
      OR     UPPER(department) = UPPER(TRIM(p_department))
      ORDER BY course_code;

    CURSOR c_scores(p_course_id NUMBER) IS
      SELECT score
      FROM   enrollments
      WHERE  course_id = p_course_id;

    v_course c_courses%ROWTYPE;
    v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER; v_ung NUMBER;
    v_grade VARCHAR2(2);
  BEGIN
    DBMS_OUTPUT.PUT_LINE('Course report: ' ||
                         NVL(p_department, 'All departments'));
    OPEN c_courses;
    LOOP
      FETCH c_courses INTO v_course;
      EXIT WHEN c_courses%NOTFOUND;

      v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_ung := 0;

      FOR s IN c_scores(v_course.course_id) LOOP
        v_grade := reg_util_pkg.letter_grade(s.score);
        IF    v_grade IS NULL THEN v_ung := v_ung + 1;
        ELSIF v_grade = 'A'   THEN v_a   := v_a + 1;
        ELSIF v_grade = 'B'   THEN v_b   := v_b + 1;
        ELSIF v_grade = 'C'   THEN v_c   := v_c + 1;
        ELSIF v_grade = 'D'   THEN v_d   := v_d + 1;
        ELSE                       v_f   := v_f + 1;
        END IF;
      END LOOP;

      DBMS_OUTPUT.PUT_LINE(
        RPAD(v_course.course_code, 8) ||
        RPAD(v_course.course_name, 30) ||
        'Seats left: ' ||
        RPAD(NVL(TO_CHAR(reg_util_pkg.seats_left(v_course.course_id)), '-'), 5) ||
        'A=' || v_a || ' B=' || v_b || ' C=' || v_c ||
        ' D=' || v_d || ' F=' || v_f || ' Ungraded=' || v_ung);
    END LOOP;
    CLOSE c_courses;
  END course_report;

  -- ------------------------------------------------------------
  -- audit_report  (NEW, Phase 4)
  -- Purpose : print the audit trail of ENROLLMENTS since p_since,
  --           grouped by enrollment, then the totals per action
  -- Params  : p_since (IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP))
  -- Rules   : R7 (reads ENROLLMENT_AUDIT); explicit outer cursor,
  --           inner cursor with a parameter in a cursor FOR loop;
  --           actions counted with CASE; no DML
  -- ------------------------------------------------------------
  PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
    -- Outer cursor: distinct enrollments that have audit rows since p_since
    CURSOR c_enr IS
      SELECT DISTINCT a.enrollment_id,
             s.first_name || ' ' || s.last_name AS student_name,
             c.course_code
      FROM   enrollment_audit a
      LEFT JOIN students s ON s.student_id = a.student_id
      LEFT JOIN courses  c ON c.course_id  = a.course_id
      WHERE  a.changed_at >= p_since
      ORDER BY a.enrollment_id;

    -- Inner cursor with a parameter: the audit rows of one enrollment
    CURSOR c_aud(p_enrollment_id NUMBER) IS
      SELECT audit_id, action, old_score, new_score,
             old_grade, new_grade, changed_by, changed_at
      FROM   enrollment_audit
      WHERE  enrollment_id = p_enrollment_id
      AND    changed_at >= p_since
      ORDER BY audit_id;

    v_enr  c_enr%ROWTYPE;
    v_ins  PLS_INTEGER := 0;
    v_upd  PLS_INTEGER := 0;
    v_del  PLS_INTEGER := 0;
  BEGIN
    DBMS_OUTPUT.PUT_LINE('Audit report since ' ||
                         TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS'));

    OPEN c_enr;
    LOOP
      FETCH c_enr INTO v_enr;
      EXIT WHEN c_enr%NOTFOUND;

      DBMS_OUTPUT.PUT_LINE('Enrollment ' || v_enr.enrollment_id || ' | ' ||
                           v_enr.student_name || ' | ' || v_enr.course_code);

      FOR r IN c_aud(v_enr.enrollment_id) LOOP
        DBMS_OUTPUT.PUT_LINE('  ' || r.action ||
          ' | score ' || NVL(TO_CHAR(r.old_score), '-') || ' -> ' ||
                         NVL(TO_CHAR(r.new_score), '-') ||
          ' | grade ' || NVL(r.old_grade, '-') || ' -> ' || NVL(r.new_grade, '-') ||
          ' | by ' || r.changed_by ||
          ' at ' || TO_CHAR(r.changed_at, 'HH24:MI:SS'));

        -- Count the actions with a CASE
        v_ins := v_ins + CASE r.action WHEN 'I' THEN 1 ELSE 0 END;
        v_upd := v_upd + CASE r.action WHEN 'U' THEN 1 ELSE 0 END;
        v_del := v_del + CASE r.action WHEN 'D' THEN 1 ELSE 0 END;
      END LOOP;
    END LOOP;
    CLOSE c_enr;

    DBMS_OUTPUT.PUT_LINE('Total: ' || v_ins || ' insert(s), ' ||
                         v_upd || ' update(s), ' || v_del || ' delete(s)');
  END audit_report;

END report_pkg;
/

SHOW ERRORS PACKAGE report_pkg
SHOW ERRORS PACKAGE BODY report_pkg