-- ===========================================
-- SCRIPT  : 05_report_pkg_audit.sql
-- Purpose : Phase 4 - report_pkg from Assignment 5 re-created
--           with the new audit_report procedure
-- Author  : Keza Uluat Kendra | ID: 29083
-- ===========================================
-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition, transcripts, course reports and the
--           ENROLLMENT_AUDIT report (Assignment 6, R7)
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report, audit_report
-- Author  : Keza Uluat Kendra | ID: 29083
-- ===========================================
CREATE OR REPLACE PACKAGE report_pkg IS
  FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;
  FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;
  PROCEDURE student_transcript(p_student_id IN NUMBER);
  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
  PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));
END report_pkg;
/

SHOW ERRORS PACKAGE report_pkg

CREATE OR REPLACE PACKAGE BODY report_pkg IS

  -- -------------------------------------------
  -- active_credits (private)
  -- Purpose : total credits of a student's Active enrollments
  -- Params  : p_student_id
  -- Rules   : R10 (only Active enrollments count)
  -- -------------------------------------------
  FUNCTION active_credits(p_student_id IN NUMBER) RETURN NUMBER IS
    v_credits NUMBER;
  BEGIN
    SELECT NVL(SUM(c.credits), 0)
    INTO v_credits
    FROM enrollments e
    JOIN courses c ON c.course_id = e.course_id
    WHERE e.student_id = p_student_id
      AND e.status = reg_constants_pkg.c_status_active;
    RETURN v_credits;
  END active_credits;

  -- -------------------------------------------
  -- tuition_for_credits
  -- Purpose : tuition for a number of credits
  -- Params  : p_credits
  -- Rules   : R10 (rate from reg_constants_pkg)
  -- -------------------------------------------
  FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  END tuition_for_credits;

  -- -------------------------------------------
  -- tuition_for_student
  -- Purpose : tuition of one student
  -- Params  : p_student_id
  -- Rules   : R10, calls tuition_for_credits
  -- -------------------------------------------
  FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN tuition_for_credits(active_credits(p_student_id));
  END tuition_for_student;

  -- -------------------------------------------
  -- student_transcript
  -- Purpose : print every course of a student, then GPA,
  --           total credits and tuition
  -- Params  : p_student_id
  -- Rules   : R6 grades, R10 tuition (cursor FOR loop)
  -- -------------------------------------------
  PROCEDURE student_transcript(p_student_id IN NUMBER) IS
    v_gpa   students.gpa%TYPE;
    v_count PLS_INTEGER := 0;
  BEGIN
    BEGIN
      SELECT gpa INTO v_gpa FROM students WHERE student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Student ' || p_student_id || ' not found');
        RETURN;
    END;

    DBMS_OUTPUT.PUT_LINE('===== Transcript: ' || reg_util_pkg.student_name(p_student_id) ||
                         ' (' || p_student_id || ') =====');
    DBMS_OUTPUT.PUT_LINE(RPAD('Code', 9) || RPAD('Course', 32) || RPAD('Cr', 4) ||
                         RPAD('Score', 12) || RPAD('Grade', 6) || 'Status');

    FOR r IN (SELECT c.course_code, c.course_name, c.credits, e.score, e.status
              FROM enrollments e
              JOIN courses c ON c.course_id = e.course_id
              WHERE e.student_id = p_student_id
              ORDER BY c.course_code) LOOP
      v_count := v_count + 1;
      DBMS_OUTPUT.PUT_LINE(RPAD(r.course_code, 9) ||
                           RPAD(SUBSTR(r.course_name, 1, 30), 32) ||
                           RPAD(r.credits, 4) ||
                           RPAD(NVL(TO_CHAR(r.score, 'FM990.0'), 'Not graded'), 12) ||
                           RPAD(NVL(reg_util_pkg.letter_grade(r.score), '-'), 6) ||
                           r.status);
    END LOOP;

    IF v_count = 0 THEN
      DBMS_OUTPUT.PUT_LINE('(no enrollments)');
    END IF;

    DBMS_OUTPUT.PUT_LINE('GPA           : ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'N/A'));
    DBMS_OUTPUT.PUT_LINE('Total credits : ' || active_credits(p_student_id));
    DBMS_OUTPUT.PUT_LINE('Tuition       : ' ||
                         reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
  END student_transcript;

  -- -------------------------------------------
  -- course_report
  -- Purpose : seats left and grade distribution per course
  -- Params  : p_department (NULL = all departments)
  -- Rules   : R3 seats, R6 grades (explicit outer cursor,
  --           parameterised inner cursor)
  -- -------------------------------------------
  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
    CURSOR c_courses IS
      SELECT course_id, course_code, course_name, department
      FROM courses
      WHERE p_department IS NULL
         OR UPPER(department) = UPPER(TRIM(p_department))
      ORDER BY department, course_code;

    CURSOR c_scores(cp_course_id NUMBER) IS
      SELECT score
      FROM enrollments
      WHERE course_id = cp_course_id;

    r_course   c_courses%ROWTYPE;
    v_grade    VARCHAR2(2);
    v_a        PLS_INTEGER;
    v_b        PLS_INTEGER;
    v_c        PLS_INTEGER;
    v_d        PLS_INTEGER;
    v_f        PLS_INTEGER;
    v_ungraded PLS_INTEGER;
    v_courses  PLS_INTEGER := 0;
  BEGIN
    DBMS_OUTPUT.PUT_LINE('===== Course report: ' || NVL(p_department, 'All departments') || ' =====');
    DBMS_OUTPUT.PUT_LINE(RPAD('Code', 9) || RPAD('Seats', 7) ||
                         'A   B   C   D   F   Ungraded');

    OPEN c_courses;
    LOOP
      FETCH c_courses INTO r_course;
      EXIT WHEN c_courses%NOTFOUND;
      v_courses := v_courses + 1;

      v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_ungraded := 0;

      FOR r_score IN c_scores(r_course.course_id) LOOP
        v_grade := reg_util_pkg.letter_grade(r_score.score);
        CASE v_grade
          WHEN 'A' THEN v_a := v_a + 1;
          WHEN 'B' THEN v_b := v_b + 1;
          WHEN 'C' THEN v_c := v_c + 1;
          WHEN 'D' THEN v_d := v_d + 1;
          WHEN 'F' THEN v_f := v_f + 1;
          ELSE v_ungraded := v_ungraded + 1;
        END CASE;
      END LOOP;

      DBMS_OUTPUT.PUT_LINE(RPAD(r_course.course_code, 9) ||
                           RPAD(NVL(TO_CHAR(reg_util_pkg.seats_left(r_course.course_id)), '-'), 7) ||
                           RPAD(v_a, 4) || RPAD(v_b, 4) || RPAD(v_c, 4) ||
                           RPAD(v_d, 4) || RPAD(v_f, 4) || v_ungraded);
    END LOOP;
    CLOSE c_courses;

    IF v_courses = 0 THEN
      DBMS_OUTPUT.PUT_LINE('(no courses found)');
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      IF c_courses%ISOPEN THEN
        CLOSE c_courses;
      END IF;
      RAISE;
  END course_report;

  -- -------------------------------------------
  -- audit_report
  -- Purpose : print every audited change since p_since,
  --           grouped by enrollment, then I/U/D totals
  -- Params  : p_since - first moment to report (default today)
  -- Rules   : R7 (explicit outer cursor, parameterised
  --           inner cursor in a cursor FOR loop)
  -- -------------------------------------------
  PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
    CURSOR c_enrollments IS
      SELECT DISTINCT enrollment_id, student_id, course_id
      FROM enrollment_audit
      WHERE changed_at >= p_since
      ORDER BY enrollment_id;

    CURSOR c_changes(p_enrollment_id NUMBER) IS
      SELECT action, old_status, new_status, old_score, new_score,
             old_grade, new_grade, changed_by, changed_at
      FROM enrollment_audit
      WHERE enrollment_id = p_enrollment_id
        AND changed_at >= p_since
      ORDER BY changed_at, audit_id;

    r_enr      c_enrollments%ROWTYPE;
    v_code     courses.course_code%TYPE;
    v_inserts  PLS_INTEGER := 0;
    v_updates  PLS_INTEGER := 0;
    v_deletes  PLS_INTEGER := 0;

    FUNCTION show(p_value IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
      RETURN NVL(p_value, 'NULL');
    END show;
  BEGIN
    DBMS_OUTPUT.PUT_LINE('===== Audit report since ' || TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS') || ' =====');

    OPEN c_enrollments;
    LOOP
      FETCH c_enrollments INTO r_enr;
      EXIT WHEN c_enrollments%NOTFOUND;

      BEGIN
        SELECT course_code INTO v_code FROM courses WHERE course_id = r_enr.course_id;
      EXCEPTION
        WHEN NO_DATA_FOUND THEN
          v_code := 'course ' || r_enr.course_id;
      END;

      DBMS_OUTPUT.PUT_LINE('Enrollment ' || r_enr.enrollment_id || ' | ' ||
                           reg_util_pkg.student_name(r_enr.student_id) || ' | ' || v_code);

      FOR r_chg IN c_changes(r_enr.enrollment_id) LOOP
        CASE r_chg.action
          WHEN 'I' THEN v_inserts := v_inserts + 1;
          WHEN 'U' THEN v_updates := v_updates + 1;
          ELSE v_deletes := v_deletes + 1;
        END CASE;

        DBMS_OUTPUT.PUT_LINE('  ' || r_chg.action ||
                             ' | status ' || show(r_chg.old_status) || ' -> ' || show(r_chg.new_status) ||
                             ' | score ' || show(TO_CHAR(r_chg.old_score, 'FM990.0')) || ' -> ' ||
                                            show(TO_CHAR(r_chg.new_score, 'FM990.0')) ||
                             ' | grade ' || show(r_chg.old_grade) || ' -> ' || show(r_chg.new_grade) ||
                             ' | by ' || r_chg.changed_by || ' at ' || TO_CHAR(r_chg.changed_at, 'HH24:MI:SS'));
      END LOOP;
    END LOOP;
    CLOSE c_enrollments;

    DBMS_OUTPUT.PUT_LINE('Totals: ' || v_inserts || ' insert(s), ' || v_updates ||
                         ' update(s), ' || v_deletes || ' delete(s)');
  EXCEPTION
    WHEN OTHERS THEN
      IF c_enrollments%ISOPEN THEN
        CLOSE c_enrollments;
      END IF;
      RAISE;
  END audit_report;

END report_pkg;
/

SHOW ERRORS PACKAGE BODY report_pkg

SET SERVEROUTPUT ON

PROMPT ===== Phase 4 test: audit_report on two re-saved enrollments, then ROLLBACK =====
VARIABLE v_since VARCHAR2(40)
EXEC :v_since := TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SS.FF6');

UPDATE enrollments SET score = score WHERE enrollment_id IN (1, 2);

EXEC report_pkg.audit_report(TO_TIMESTAMP(:v_since, 'YYYY-MM-DD HH24:MI:SS.FF6'));

ROLLBACK;

SELECT COUNT(*) AS audit_rows_after_rollback FROM enrollment_audit;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REPORT_PKG';
