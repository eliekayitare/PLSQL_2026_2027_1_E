-- =====================================================================
-- INSY 8311 - Assignment 4 : AUCA Registrar Module
-- Script  : 04_batch_and_reports.sql   (Phase 3 - cursors)
-- Purpose : batch GPA recalculation and the course report
-- Run as  : lecturer user in XEPDB1, after 03_procedures.sql
-- Note    : the test blocks ROLLBACK after each batch call (R9: the caller
--           decides), so the data stays untouched for Phase 4.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : recalculates the GPA of every Active student that has at
--           least p_min_graded graded courses and counts the results
-- Params  : p_min_graded IN  NUMBER DEFAULT 1
--           p_changed    OUT NUMBER  (students whose GPA changed)
--           p_unchanged  OUT NUMBER  (processed students whose GPA stayed)
-- Returns : nothing (counters in the OUT parameters). Students with fewer
--           graded courses than p_min_graded are skipped, not counted.
-- Rules   : R1 (Active only), R7 (via pr_recalculate_gpa), R8, R9
-- Author  : SINGIZWA Benitha | ID: 27908
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
  p_min_graded IN  NUMBER DEFAULT 1,
  p_changed    OUT NUMBER,
  p_unchanged  OUT NUMBER
) AS
  v_old students.gpa%TYPE;
  v_new students.gpa%TYPE;
BEGIN
  p_changed   := 0;
  p_unchanged := 0;

  FOR r IN (SELECT s.student_id,
                   (SELECT COUNT(e.score)
                    FROM   enrollments e
                    WHERE  e.student_id = s.student_id) AS graded_count
            FROM   students s
            WHERE  s.status = 'Active'
            ORDER  BY s.student_id)
  LOOP
    IF r.graded_count >= p_min_graded THEN
      pr_recalculate_gpa(r.student_id, v_old, v_new);

      IF NVL(v_new, -1) <> NVL(v_old, -1) THEN
        p_changed := p_changed + 1;
      ELSE
        p_unchanged := p_unchanged + 1;
      END IF;
    END IF;
  END LOOP;
END pr_recalculate_all_gpas;
/

-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : prints a report per course: instructor, seats left, number
--           graded, average score and grade distribution, then a total
-- Params  : p_department IN courses.department%TYPE DEFAULT NULL
--           (NULL = all departments)
-- Returns : nothing (prints with DBMS_OUTPUT)
-- Rules   : R3 (seats via fn_seats_left), R6 (grade via fn_letter_grade)
-- Author  : SINGIZWA Benitha | ID: 27908
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
  p_department IN courses.department%TYPE DEFAULT NULL
) AS
  -- outer cursor: the courses of the department (or of all departments)
  CURSOR c_courses IS
    SELECT course_id, course_code, course_name, instructor, department
    FROM   courses
    WHERE  p_department IS NULL
    OR     UPPER(department) = UPPER(p_department)
    ORDER  BY department, course_code;

  -- inner cursor with a parameter: the enrollments of one course
  CURSOR c_enrollments (p_course_id courses.course_id%TYPE) IS
    SELECT score
    FROM   enrollments
    WHERE  course_id = p_course_id;

  v_course  c_courses%ROWTYPE;

  -- per-course counters
  v_graded  NUMBER;
  v_sum     NUMBER;
  v_a       NUMBER;
  v_b       NUMBER;
  v_c       NUMBER;
  v_d       NUMBER;
  v_f       NUMBER;

  -- department totals
  t_courses NUMBER := 0;
  t_graded  NUMBER := 0;
  t_sum     NUMBER := 0;
  t_a       NUMBER := 0;
  t_b       NUMBER := 0;
  t_c       NUMBER := 0;
  t_d       NUMBER := 0;
  t_f       NUMBER := 0;

  v_title   VARCHAR2(60) := NVL(p_department, 'ALL DEPARTMENTS');
BEGIN
  DBMS_OUTPUT.PUT_LINE(RPAD('=', 70, '='));
  DBMS_OUTPUT.PUT_LINE('COURSE REPORT - ' || v_title);
  DBMS_OUTPUT.PUT_LINE(RPAD('=', 70, '='));

  OPEN c_courses;
  LOOP
    FETCH c_courses INTO v_course;
    EXIT WHEN c_courses%NOTFOUND;

    v_graded := 0;  v_sum := 0;
    v_a := 0;  v_b := 0;  v_c := 0;  v_d := 0;  v_f := 0;

    FOR e IN c_enrollments(v_course.course_id) LOOP
      IF e.score IS NOT NULL THEN
        v_graded := v_graded + 1;
        v_sum    := v_sum + e.score;

        CASE fn_letter_grade(e.score)
          WHEN 'A' THEN v_a := v_a + 1;
          WHEN 'B' THEN v_b := v_b + 1;
          WHEN 'C' THEN v_c := v_c + 1;
          WHEN 'D' THEN v_d := v_d + 1;
          ELSE          v_f := v_f + 1;
        END CASE;
      END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' - ' || v_course.course_name ||
                         '  [' || v_course.department || ']');
    DBMS_OUTPUT.PUT_LINE('   Instructor : ' || v_course.instructor);
    DBMS_OUTPUT.PUT_LINE('   Seats left : ' || fn_seats_left(v_course.course_id));
    DBMS_OUTPUT.PUT_LINE('   Graded     : ' || v_graded || '   Average score: ' ||
                         CASE WHEN v_graded = 0 THEN 'n/a'
                              ELSE TO_CHAR(ROUND(v_sum / v_graded, 2), 'FM990.00') END);
    DBMS_OUTPUT.PUT_LINE('   Grades     : A=' || v_a || '  B=' || v_b || '  C=' || v_c ||
                         '  D=' || v_d || '  F=' || v_f);
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 70, '-'));

    t_courses := t_courses + 1;
    t_graded  := t_graded + v_graded;
    t_sum     := t_sum + v_sum;
    t_a := t_a + v_a;  t_b := t_b + v_b;  t_c := t_c + v_c;
    t_d := t_d + v_d;  t_f := t_f + v_f;
  END LOOP;
  CLOSE c_courses;

  IF t_courses = 0 THEN
    DBMS_OUTPUT.PUT_LINE('No courses found for department: ' || v_title);
  ELSE
    DBMS_OUTPUT.PUT_LINE('TOTAL ' || v_title || ': ' || t_courses || ' courses, ' ||
                         t_graded || ' graded, average ' ||
                         CASE WHEN t_graded = 0 THEN 'n/a'
                              ELSE TO_CHAR(ROUND(t_sum / t_graded, 2), 'FM990.00') END ||
                         ', A=' || t_a || ' B=' || t_b || ' C=' || t_c ||
                         ' D=' || t_d || ' F=' || t_f);
  END IF;
  DBMS_OUTPUT.PUT_LINE(RPAD('=', 70, '='));
END pr_course_report;
/

-- ---------------------------------------------------------------------
-- Compile check
-- ---------------------------------------------------------------------
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
ORDER  BY object_name;

-- ---------------------------------------------------------------------
-- 3.1 Test: batch GPA recalculation
--     Call 1 uses the default (p_min_graded = 1): only the OUT parameters
--     are named. Call 2 uses named notation with p_min_graded => 3.
--     ROLLBACK after each call so both calls see the original data.
-- ---------------------------------------------------------------------
DECLARE
  v_changed   NUMBER;
  v_unchanged NUMBER;
BEGIN
  pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
  DBMS_OUTPUT.PUT_LINE('Call 1 (default, min 1 graded): changed = ' || v_changed ||
                       ', unchanged = ' || v_unchanged);
  ROLLBACK;

  pr_recalculate_all_gpas(p_min_graded => 3,
                          p_changed    => v_changed,
                          p_unchanged  => v_unchanged);
  DBMS_OUTPUT.PUT_LINE('Call 2 (named, min 3 graded)  : changed = ' || v_changed ||
                       ', unchanged = ' || v_unchanged);
  ROLLBACK;
END;
/

-- ---------------------------------------------------------------------
-- 3.2 Test: course report (positional, named, no argument)
-- ---------------------------------------------------------------------
BEGIN
  pr_course_report('Computer Science');               -- positional notation
END;
/

BEGIN
  pr_course_report(p_department => 'English');        -- named notation
END;
/

BEGIN
  pr_course_report;                                   -- no argument: all departments
END;
/
