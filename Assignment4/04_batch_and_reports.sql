-- ============================================================
-- Assignment 4: The AUCA Registrar Module
-- Script  : 04_batch_and_reports.sql   (Phase 3 - cursors)
-- Course  : INSY 8311 - Database Development with PL/SQL
-- Author  : Samuella | ID: 28288
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : recalculates the GPA of every Active student who has at
--           least p_min_graded graded courses (cursor FOR loop) and
--           counts how many GPAs changed and how many stayed the same
-- Params  : p_min_graded IN  NUMBER DEFAULT 1
--           p_changed    OUT NUMBER  (GPAs that changed)
--           p_unchanged  OUT NUMBER  (GPAs that stayed the same)
-- Rules   : R7, R8 (through pr_recalculate_gpa), R9
-- Author  : Samuella | ID: 28288
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
  p_min_graded IN  NUMBER DEFAULT 1,
  p_changed    OUT NUMBER,
  p_unchanged  OUT NUMBER
)
IS
  v_old_gpa students.gpa%TYPE;
  v_new_gpa students.gpa%TYPE;
BEGIN
  p_changed   := 0;
  p_unchanged := 0;

  FOR r IN (SELECT s.student_id,
                   (SELECT COUNT(e.score)
                    FROM   enrollments e
                    WHERE  e.student_id = s.student_id) AS graded_courses
            FROM   students s
            WHERE  s.status = 'Active'
            ORDER  BY s.student_id)
  LOOP
    IF r.graded_courses >= p_min_graded THEN
      pr_recalculate_gpa(r.student_id, v_old_gpa, v_new_gpa);

      IF NVL(v_old_gpa, -1) = NVL(v_new_gpa, -1) THEN
        p_unchanged := p_unchanged + 1;
      ELSE
        p_changed := p_changed + 1;
      END IF;
    END IF;
  END LOOP;
END pr_recalculate_all_gpas;
/

-- PROCEDURE: pr_course_report
-- Purpose : prints a report per course (instructor, seats left, number
--           graded, average score, grade distribution) and a total line.
--           Outer explicit cursor over the courses, inner cursor with a
--           parameter over each course's enrollments.
-- Params  : p_department IN courses.department%TYPE DEFAULT NULL
--           (NULL means all departments)
-- Rules   : R3 (seats left through fn_seats_left), R6 (fallback letter
--           when a graded row has no grade), R9
-- Author  : Samuella | ID: 28288

CREATE OR REPLACE PROCEDURE pr_course_report (
  p_department IN courses.department%TYPE DEFAULT NULL
)
IS
  -- outer cursor: the courses of the department (or all courses)
  CURSOR c_courses IS
    SELECT course_id, course_code, course_name, instructor, department
    FROM   courses
    WHERE  p_department IS NULL
       OR  department = p_department
    ORDER  BY department, course_code;

  -- inner cursor with a parameter: the enrollments of one course
  CURSOR c_enrollments (p_course_id courses.course_id%TYPE) IS
    SELECT score, grade
    FROM   enrollments
    WHERE  course_id = p_course_id;

  v_course      c_courses%ROWTYPE;

  v_graded      NUMBER;
  v_sum         NUMBER;
  v_a           NUMBER;
  v_b           NUMBER;
  v_c           NUMBER;
  v_d           NUMBER;
  v_f           NUMBER;
  v_avg_txt     VARCHAR2(10);

  v_tot_courses NUMBER := 0;
  v_tot_graded  NUMBER := 0;
  v_tot_sum     NUMBER := 0;
  v_tot_a       NUMBER := 0;
  v_tot_b       NUMBER := 0;
  v_tot_c       NUMBER := 0;
  v_tot_d       NUMBER := 0;
  v_tot_f       NUMBER := 0;
BEGIN
  DBMS_OUTPUT.PUT_LINE('=== COURSE REPORT: ' || NVL(p_department, 'All departments') || ' ===');

  OPEN c_courses;
  LOOP
    FETCH c_courses INTO v_course;
    EXIT WHEN c_courses%NOTFOUND;

    v_graded := 0;
    v_sum    := 0;
    v_a := 0;
    v_b := 0;
    v_c := 0;
    v_d := 0;
    v_f := 0;

    FOR r IN c_enrollments(v_course.course_id) LOOP
      IF r.score IS NOT NULL THEN
        v_graded := v_graded + 1;
        v_sum    := v_sum + r.score;

        CASE UPPER(NVL(r.grade, fn_letter_grade(r.score)))
          WHEN 'A' THEN v_a := v_a + 1;
          WHEN 'B' THEN v_b := v_b + 1;
          WHEN 'C' THEN v_c := v_c + 1;
          WHEN 'D' THEN v_d := v_d + 1;
          WHEN 'F' THEN v_f := v_f + 1;
          ELSE NULL;
        END CASE;
      END IF;
    END LOOP;

    IF v_graded > 0 THEN
      v_avg_txt := TO_CHAR(ROUND(v_sum / v_graded, 2), 'FM990.00');
    ELSE
      v_avg_txt := 'n/a';
    END IF;

    DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' - ' || v_course.course_name
                         || ' (Instructor: ' || v_course.instructor || ')');
    DBMS_OUTPUT.PUT_LINE('    Seats left: ' || fn_seats_left(v_course.course_id)
                         || ' | Graded: ' || v_graded
                         || ' | Average: ' || v_avg_txt
                         || ' | A:' || v_a || ' B:' || v_b || ' C:' || v_c
                         || ' D:' || v_d || ' F:' || v_f);

    v_tot_courses := v_tot_courses + 1;
    v_tot_graded  := v_tot_graded + v_graded;
    v_tot_sum     := v_tot_sum + v_sum;
    v_tot_a := v_tot_a + v_a;
    v_tot_b := v_tot_b + v_b;
    v_tot_c := v_tot_c + v_c;
    v_tot_d := v_tot_d + v_d;
    v_tot_f := v_tot_f + v_f;
  END LOOP;
  CLOSE c_courses;

  IF v_tot_courses = 0 THEN
    DBMS_OUTPUT.PUT_LINE('No courses found for this department.');
    RETURN;
  END IF;

  IF v_tot_graded > 0 THEN
    v_avg_txt := TO_CHAR(ROUND(v_tot_sum / v_tot_graded, 2), 'FM990.00');
  ELSE
    v_avg_txt := 'n/a';
  END IF;

  DBMS_OUTPUT.PUT_LINE('TOTAL ' || NVL(p_department, 'All departments') || ': '
                       || v_tot_courses || ' courses | Graded: ' || v_tot_graded
                       || ' | Average: ' || v_avg_txt
                       || ' | A:' || v_tot_a || ' B:' || v_tot_b || ' C:' || v_tot_c
                       || ' D:' || v_tot_d || ' F:' || v_tot_f);
END pr_course_report;
/

-- ------------------------------------------------------------
-- Test 3.1: pr_recalculate_all_gpas, called twice.
-- The default call needs named notation for the OUT parameters
-- so a positional call cannot skip p_min_graded.
-- A ROLLBACK follows each call so that both calls start from the
-- original data and the Phase 4 test sees the original GPAs.
-- ------------------------------------------------------------
DECLARE
  v_changed   NUMBER;
  v_unchanged NUMBER;
BEGIN
  -- Call 1: default p_min_graded (= 1)
  pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
  DBMS_OUTPUT.PUT_LINE('Call 1 (default, min graded = 1): changed = ' || v_changed
                       || ', unchanged = ' || v_unchanged);
  ROLLBACK;

  -- Call 2: named notation with p_min_graded => 3
  pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
  DBMS_OUTPUT.PUT_LINE('Call 2 (p_min_graded => 3):       changed = ' || v_changed
                       || ', unchanged = ' || v_unchanged);
  ROLLBACK;
END;
/

-- ------------------------------------------------------------
-- Test 3.2: pr_course_report 
-- ------------------------------------------------------------
BEGIN
  pr_course_report('Computer Science');  
END;
/

BEGIN
  pr_course_report(p_department => 'English');   
END;
/

BEGIN
  pr_course_report; 
END;
/

ROLLBACK;
