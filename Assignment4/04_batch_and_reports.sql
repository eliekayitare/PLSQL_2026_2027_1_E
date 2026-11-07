-- ============================================================
-- Assignment 4: The AUCA Registrar Module
-- Phase 3: Batch Processing and Reports with Cursors
-- Author : Hornella Murerwa | ID: 28229
-- Branch : 28229_hornella_murerwa_assignment4
-- Database: XEPDB1, lecturer user
-- Run with: Run Script (F5) in SQL Developer, after 01, 02 and 03.
-- The two test blocks for 3.1 end with ROLLBACK, so the data is
-- unchanged afterwards and this file can be run again and again.
-- ============================================================

SET SERVEROUTPUT ON


-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : recalculates the GPA of every Active student who has at
--           least p_min_graded graded courses, and counts the results
-- Params  : p_min_graded IN  NUMBER DEFAULT 1
--           p_changed    OUT NUMBER  (GPAs that changed)
--           p_unchanged  OUT NUMBER  (GPAs that stayed the same)
-- Rules   : R7, R8 (through pr_recalculate_gpa), R9 (no COMMIT / ROLLBACK)
-- Author  : Hornella Murerwa | ID: 28229
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
  p_min_graded IN  NUMBER DEFAULT 1,
  p_changed    OUT NUMBER,
  p_unchanged  OUT NUMBER
)
IS
  -- Active students with at least p_min_graded graded enrollments
  CURSOR c_students IS
    SELECT s.student_id
      FROM students s
     WHERE s.status = 'Active'
       AND (SELECT COUNT(*)
              FROM enrollments e
             WHERE e.student_id = s.student_id
               AND e.score IS NOT NULL) >= p_min_graded
     ORDER BY s.student_id;

  v_old students.gpa%TYPE;
  v_new students.gpa%TYPE;
BEGIN
  -- OUT parameters start as NULL, so set the counters to 0 first
  p_changed   := 0;
  p_unchanged := 0;

  FOR r IN c_students LOOP
    pr_recalculate_gpa(r.student_id, v_old, v_new);

    IF v_new = v_old THEN
      p_unchanged := p_unchanged + 1;
    ELSE
      p_changed := p_changed + 1;
    END IF;
  END LOOP;
END pr_recalculate_all_gpas;
/


-- Test (task 3.1): one call with the default, one with named notation.
-- ROLLBACK between the calls so both start from the same data.
DECLARE
  v_changed   NUMBER;
  v_unchanged NUMBER;
  v_logs      NUMBER;
  v_gpa       students.gpa%TYPE;
BEGIN
  -- Call 1: p_min_graded left at its default (1)
  pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
  SELECT COUNT(*) INTO v_logs FROM registrar_log WHERE action = 'GPA_UPDATE';
  DBMS_OUTPUT.PUT_LINE('Default (min 1)   -> changed: ' || v_changed
                       || ', unchanged: ' || v_unchanged
                       || ', processed: ' || (v_changed + v_unchanged)
                       || ', GPA_UPDATE log rows: ' || v_logs);
  ROLLBACK;

  -- Call 2: named notation, only students with at least 3 graded courses
  pr_recalculate_all_gpas(p_min_graded => 3,
                          p_changed    => v_changed,
                          p_unchanged  => v_unchanged);
  SELECT COUNT(*) INTO v_logs FROM registrar_log WHERE action = 'GPA_UPDATE';
  DBMS_OUTPUT.PUT_LINE('p_min_graded => 3 -> changed: ' || v_changed
                       || ', unchanged: ' || v_unchanged
                       || ', processed: ' || (v_changed + v_unchanged)
                       || ', GPA_UPDATE log rows: ' || v_logs);
  ROLLBACK;

  SELECT gpa INTO v_gpa FROM students WHERE student_id = 1001;
  SELECT COUNT(*) INTO v_logs FROM registrar_log;
  DBMS_OUTPUT.PUT_LINE('After rollback, GPA of 1001: ' || TO_CHAR(v_gpa, 'FM0.00'));
  DBMS_OUTPUT.PUT_LINE('After rollback, log rows   : ' || v_logs);
END;
/


-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : prints a report for each course of a department: instructor,
--           seats left, graded count, average score, grade distribution,
--           and a department total line
-- Params  : p_department IN VARCHAR2 DEFAULT NULL (NULL = all departments)
-- Rules   : R6 (letter grades), R9 (read-only, no COMMIT / ROLLBACK)
-- Author  : Hornella Murerwa | ID: 28229
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
  p_department IN VARCHAR2 DEFAULT NULL
)
IS
  -- Outer cursor (explicit): the courses of the department, or all courses
  CURSOR c_courses IS
    SELECT *
      FROM courses
     WHERE p_department IS NULL
        OR department = p_department
     ORDER BY department, course_code;

  -- Inner cursor with a parameter: the enrollments of one course
  CURSOR c_enrollments (p_course_id courses.course_id%TYPE) IS
    SELECT score
      FROM enrollments
     WHERE course_id = p_course_id;

  v_course        courses%ROWTYPE;
  v_graded        NUMBER;
  v_sum           NUMBER;
  v_a             NUMBER;
  v_b             NUMBER;
  v_c             NUMBER;
  v_d             NUMBER;
  v_f             NUMBER;
  v_total_courses NUMBER := 0;
  v_total_graded  NUMBER := 0;
  v_total_sum     NUMBER := 0;
BEGIN
  DBMS_OUTPUT.PUT_LINE('=== Course report: ' || NVL(p_department, 'All departments') || ' ===');

  OPEN c_courses;
  LOOP
    FETCH c_courses INTO v_course;
    EXIT WHEN c_courses%NOTFOUND;

    -- Reset the counters for each course
    v_graded := 0;  v_sum := 0;
    v_a := 0;  v_b := 0;  v_c := 0;  v_d := 0;  v_f := 0;

    FOR e IN c_enrollments(v_course.course_id) LOOP
      IF e.score IS NOT NULL THEN
        v_graded := v_graded + 1;
        v_sum    := v_sum + e.score;

        -- Grade distribution: count each letter grade with a CASE
        CASE fn_letter_grade(e.score)
          WHEN 'A' THEN v_a := v_a + 1;
          WHEN 'B' THEN v_b := v_b + 1;
          WHEN 'C' THEN v_c := v_c + 1;
          WHEN 'D' THEN v_d := v_d + 1;
          ELSE          v_f := v_f + 1;
        END CASE;
      END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' - ' || v_course.course_name
                         || ' | Instructor: ' || v_course.instructor);
    DBMS_OUTPUT.PUT_LINE('    Seats left: ' || fn_seats_left(v_course.course_id)
                         || ' | Graded: ' || v_graded
                         || ' | Average: '
                         || CASE WHEN v_graded = 0 THEN 'n/a'
                                 ELSE TO_CHAR(ROUND(v_sum / v_graded, 1), 'FM990.0') END);
    DBMS_OUTPUT.PUT_LINE('    Grades -> A: ' || v_a || '  B: ' || v_b || '  C: ' || v_c
                         || '  D: ' || v_d || '  F: ' || v_f);

    v_total_courses := v_total_courses + 1;
    v_total_graded  := v_total_graded + v_graded;
    v_total_sum     := v_total_sum + v_sum;
  END LOOP;
  CLOSE c_courses;

  IF v_total_courses = 0 THEN
    DBMS_OUTPUT.PUT_LINE('No courses found for department: ' || p_department);
  ELSE
    -- Overall average = all scores added up / all graded enrollments
    DBMS_OUTPUT.PUT_LINE('DEPARTMENT TOTAL (' || NVL(p_department, 'All departments') || '): '
                         || v_total_courses || ' courses, ' || v_total_graded || ' graded, average '
                         || CASE WHEN v_total_graded = 0 THEN 'n/a'
                                 ELSE TO_CHAR(ROUND(v_total_sum / v_total_graded, 1), 'FM990.0') END);
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    -- Do not leave the cursor open if something goes wrong
    IF c_courses%ISOPEN THEN
      CLOSE c_courses;
    END IF;
    RAISE;
END pr_course_report;
/


-- Test (task 3.2): the three required ways of calling the report.

-- Call 1: positional notation
BEGIN
  pr_course_report('Computer Science');
END;
/

-- Call 2: named notation
BEGIN
  pr_course_report(p_department => 'English');
END;
/

-- Call 3: no argument (all departments)
BEGIN
  pr_course_report;
END;
/
