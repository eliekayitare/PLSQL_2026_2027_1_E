-- ===========================================
-- PACKAGE : report_pkg (Project 6 version)
-- Purpose : tuition (R10 of P5), transcript, course report,
--           and the new audit report over ENROLLMENT_AUDIT (R7)
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report, audit_report
-- Author  : Barahira Shimwa Organ | ID: 28993
-- ===========================================
CREATE OR REPLACE PACKAGE report_pkg IS
  FUNCTION  tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;
  FUNCTION  tuition_for_credits(p_credits    IN NUMBER) RETURN NUMBER;
  PROCEDURE student_transcript(p_student_id IN NUMBER);
  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
  PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg IS

  -- tuition_for_credits: credits * rate (P5 R10)
  FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  END tuition_for_credits;

  -- tuition_for_student: over Active enrollments, calls tuition_for_credits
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

  -- student_transcript: cursor FOR loop, then GPA / credits / tuition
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
      || reg_util_pkg.student_name(p_student_id) || ' (' || p_student_id || ') =====');
    FOR r IN (SELECT c.course_code, c.course_name, c.credits, e.score, e.status
                FROM enrollments e JOIN courses c ON c.course_id = e.course_id
               WHERE e.student_id = p_student_id
               ORDER BY c.course_code)
    LOOP
      v_lines := v_lines + 1;
      IF r.status = reg_constants_pkg.c_status_active THEN
        v_credits := v_credits + r.credits;
      END IF;
      DBMS_OUTPUT.PUT_LINE(RPAD(r.course_code, 8) || RPAD(r.course_name, 32)
        || RPAD(r.credits || ' cr', 7)
        || RPAD(NVL(TO_CHAR(r.score), 'Not graded'), 12)
        || NVL(reg_util_pkg.letter_grade(r.score), '-'));
    END LOOP;
    IF v_lines = 0 THEN
      DBMS_OUTPUT.PUT_LINE('No enrollments');
    END IF;
    DBMS_OUTPUT.PUT_LINE('GPA: ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'n/a')
      || ' | Active credits: ' || v_credits || ' | Tuition: '
      || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
  END student_transcript;

  -- course_report: explicit outer cursor + parameterised inner cursor
  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
    CURSOR c_courses IS
      SELECT course_id, course_code, course_name
        FROM courses
       WHERE p_department IS NULL OR department = p_department
       ORDER BY course_code;
    CURSOR c_enr (cp_course_id NUMBER) IS
      SELECT score FROM enrollments WHERE course_id = cp_course_id;
    v_course   c_courses%ROWTYPE;
    v_score    enrollments.score%TYPE;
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
          ELSE v_ungraded := v_ungraded + 1;
        END CASE;
      END LOOP;
      CLOSE c_enr;
      DBMS_OUTPUT.PUT_LINE(RPAD(v_course.course_code, 8) || RPAD(v_course.course_name, 32)
        || 'Seats left: ' || reg_util_pkg.seats_left(v_course.course_id));
      DBMS_OUTPUT.PUT_LINE('        A=' || v_a || ' B=' || v_b || ' C=' || v_c
        || ' D=' || v_d || ' F=' || v_f || ' Ungraded=' || v_ungraded);
    END LOOP;
    CLOSE c_courses;
    IF v_count = 0 THEN
      DBMS_OUTPUT.PUT_LINE('No courses found for: ' || p_department);
    END IF;
  END course_report;

  -- -------------------------------------------
  -- audit_report (NEW in Project 6)
  -- Purpose: per audited enrollment, one line per change since p_since,
  --          then the number of inserts, updates and deletes
  -- Params : p_since IN TIMESTAMP (default: start of today)
  -- Rules  : R7; explicit outer cursor, parameterised inner cursor
  -- -------------------------------------------
  PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
    CURSOR c_audited IS
      SELECT DISTINCT enrollment_id
        FROM enrollment_audit
       WHERE changed_at >= p_since
       ORDER BY enrollment_id;

    CURSOR c_changes (p_enrollment_id NUMBER) IS
      SELECT action, student_id, course_id,
             old_status, new_status, old_score, new_score,
             old_grade, new_grade, changed_by, changed_at
        FROM enrollment_audit
       WHERE enrollment_id = p_enrollment_id
         AND changed_at >= p_since
       ORDER BY audit_id;

    v_enr_id   enrollment_audit.enrollment_id%TYPE;
    v_student  enrollment_audit.student_id%TYPE;
    v_course   enrollment_audit.course_id%TYPE;
    v_code     courses.course_code%TYPE;
    v_inserts  PLS_INTEGER := 0;
    v_updates  PLS_INTEGER := 0;
    v_deletes  PLS_INTEGER := 0;
  BEGIN
    DBMS_OUTPUT.PUT_LINE('===== AUDIT REPORT since '
      || TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS') || ' =====');

    OPEN c_audited;
    LOOP
      FETCH c_audited INTO v_enr_id;
      EXIT WHEN c_audited%NOTFOUND;

      SELECT MAX(student_id), MAX(course_id) INTO v_student, v_course
        FROM enrollment_audit WHERE enrollment_id = v_enr_id;
      SELECT MAX(course_code) INTO v_code FROM courses WHERE course_id = v_course;

      DBMS_OUTPUT.PUT_LINE('Enrollment ' || v_enr_id || ' | '
        || reg_util_pkg.student_name(v_student) || ' | ' || NVL(v_code, '?'));

      FOR r IN c_changes(v_enr_id) LOOP
        CASE r.action
          WHEN 'I' THEN v_inserts := v_inserts + 1;
          WHEN 'U' THEN v_updates := v_updates + 1;
          WHEN 'D' THEN v_deletes := v_deletes + 1;
        END CASE;

        DBMS_OUTPUT.PUT_LINE('   ' || r.action
          || ' | status ' || NVL(r.old_status, '-') || ' -> ' || NVL(r.new_status, '-')
          || ' | score '  || NVL(TO_CHAR(r.old_score), '-') || ' -> '
                          || NVL(TO_CHAR(r.new_score), '-')
          || ' | grade '  || NVL(r.old_grade, '-') || ' -> ' || NVL(r.new_grade, '-')
          || ' | by ' || r.changed_by || ' at ' || TO_CHAR(r.changed_at, 'HH24:MI:SS'));
      END LOOP;
    END LOOP;
    CLOSE c_audited;

    DBMS_OUTPUT.PUT_LINE('Totals: inserts=' || v_inserts
      || ', updates=' || v_updates || ', deletes=' || v_deletes);
  END audit_report;

END report_pkg;
/

-- ---------- Quick test (undone with ROLLBACK) ----------
SET SERVEROUTPUT ON SIZE UNLIMITED
BEGIN
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  VALUES (enrollment_seq.NEXTVAL, 1010, 103);
  UPDATE enrollments SET score = score WHERE enrollment_id IN (1, 2);
  report_pkg.audit_report;
END;
/
ROLLBACK;