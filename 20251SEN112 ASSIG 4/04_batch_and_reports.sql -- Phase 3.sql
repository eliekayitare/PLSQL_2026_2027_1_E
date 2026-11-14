-- ================================================================================
-- PHASE 3: Batch processing and reports with cursors
-- 3.1 PROCEDURE: pr_recalculate_all_gpas
-- Purpose : recalculates the GPA of every Active student with enough graded courses
-- Params : p_min_graded IN  NUMBER DEFAULT 1
--          p_changed    OUT NUMBER (GPAs that changed)
--          p_unchanged  OUT NUMBER (GPAs that stayed the same)
-- Rules : R7, R8 (through pr_recalculate_gpa), R9
-- Author : [kayitesi] | ID: [20251SEN112]
-- =================================================================================
SET SERVEROUTPUT ON;
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
  p_min_graded IN  NUMBER DEFAULT 1,
  p_changed    OUT NUMBER,
  p_unchanged  OUT NUMBER
) IS
  v_old students.gpa%TYPE;
  v_new students.gpa%TYPE;
BEGIN
  p_changed   := 0;
  p_unchanged := 0;

  FOR r IN (SELECT s.student_id,
                   (SELECT COUNT(*)
                    FROM   enrollments e
                    WHERE  e.student_id = s.student_id
                    AND    e.score IS NOT NULL) AS graded_cnt
            FROM   students s
            WHERE  s.status = 'Active'
            ORDER BY s.student_id)
  LOOP
    IF r.graded_cnt >= p_min_graded THEN
      pr_recalculate_gpa(r.student_id, v_old, v_new);
      IF v_old IS NULL OR v_old <> v_new THEN
        p_changed := p_changed + 1;
      ELSE
        p_unchanged := p_unchanged + 1;
      END IF;
    END IF;
  END LOOP;
END;
/

-- ==========================================================================================
-- 3.2 PROCEDURE: pr_course_report
-- Purpose : prints a report per course (instructor, seats, graded, average, A-F distribution)
-- Params : p_department IN VARCHAR2 DEFAULT NULL (NULL = all departments)
-- Rules : R3 (via fn_seats_left), R6 (via fn_letter_grade)
-- Author : [kayitesi costah] | ID: [20251SEN112]
-- ===========================================================================================
SET SERVEROUTPUT ON;
CREATE OR REPLACE PROCEDURE pr_course_report (
  p_department IN VARCHAR2 DEFAULT NULL
) IS
  CURSOR c_courses IS
    SELECT c.course_id,
           c.course_code,
           c.course_name,
           c.instructor
    FROM   courses c
    WHERE  p_department IS NULL
       OR  c.department = p_department
    ORDER BY c.course_code;

  CURSOR c_enr (p_course_id courses.course_id%TYPE) IS
    SELECT score
    FROM   enrollments
    WHERE  course_id = p_course_id
    AND    status = 'Active';

  v_course   c_courses%ROWTYPE;
  v_enr      c_enr%ROWTYPE;

  v_graded   NUMBER;
  v_sum      NUMBER;
  v_a        NUMBER;
  v_b        NUMBER;
  v_c        NUMBER;
  v_d        NUMBER;
  v_f        NUMBER;

  t_courses  NUMBER := 0;
  t_graded   NUMBER := 0;
  t_sum      NUMBER := 0;
  t_a        NUMBER := 0;
  t_b        NUMBER := 0;
  t_c        NUMBER := 0;
  t_d        NUMBER := 0;
  t_f        NUMBER := 0;
BEGIN
  DBMS_OUTPUT.PUT_LINE('COURSE REPORT - ' || NVL(p_department, 'All departments'));
  DBMS_OUTPUT.PUT_LINE(RPAD('-', 70, '-'));

  OPEN c_courses;
  LOOP
    FETCH c_courses INTO v_course;
    EXIT WHEN c_courses%NOTFOUND;

    v_graded := 0; v_sum := 0;
    v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;

    OPEN c_enr(v_course.course_id);
    LOOP
      FETCH c_enr INTO v_enr;
      EXIT WHEN c_enr%NOTFOUND;
      IF v_enr.score IS NOT NULL THEN
        v_graded := v_graded + 1;
        v_sum    := v_sum + v_enr.score;
        CASE fn_letter_grade(v_enr.score)
          WHEN 'A' THEN v_a := v_a + 1;
          WHEN 'B' THEN v_b := v_b + 1;
          WHEN 'C' THEN v_c := v_c + 1;
          WHEN 'D' THEN v_d := v_d + 1;
          ELSE          v_f := v_f + 1;
        END CASE;
      END IF;
    END LOOP;
    CLOSE c_enr;

    DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' - ' || v_course.course_name);
    DBMS_OUTPUT.PUT_LINE('  Instructor : ' || NVL(v_course.instructor, 'n/a'));
    DBMS_OUTPUT.PUT_LINE('  Seats left : ' || fn_seats_left(v_course.course_id));
    DBMS_OUTPUT.PUT_LINE('  Graded     : ' || v_graded
                         || ' | Average: ' || NVL(TO_CHAR(ROUND(v_sum / NULLIF(v_graded, 0), 2)), 'n/a'));
    DBMS_OUTPUT.PUT_LINE('  Grades     : A=' || v_a || ' B=' || v_b || ' C=' || v_c
                         || ' D=' || v_d || ' F=' || v_f);

    t_courses := t_courses + 1;
    t_graded  := t_graded + v_graded;
    t_sum     := t_sum + v_sum;
    t_a := t_a + v_a; t_b := t_b + v_b; t_c := t_c + v_c;
    t_d := t_d + v_d; t_f := t_f + v_f;
  END LOOP;
  CLOSE c_courses;

  DBMS_OUTPUT.PUT_LINE(RPAD('-', 70, '-'));
  DBMS_OUTPUT.PUT_LINE('TOTAL ' || NVL(p_department, 'All departments')
                       || ': courses=' || t_courses
                       || ', graded=' || t_graded
                       || ', average=' || NVL(TO_CHAR(ROUND(t_sum / NULLIF(t_graded, 0), 2)), 'n/a')
                       || ', A=' || t_a || ' B=' || t_b || ' C=' || t_c
                       || ' D=' || t_d || ' F=' || t_f);
END ;
/

-- ====================================================
-- Tests (the caller decides: everything is rolled back)
-- ====================================================
-- pr_recalculate_all_gpas: default value, then named notation
DECLARE
  v_changed   NUMBER;
  v_unchanged NUMBER;
BEGIN
  pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
  DBMS_OUTPUT.PUT_LINE('Default (p_min_graded=1): changed=' || v_changed || ', unchanged=' || v_unchanged);
  ROLLBACK;

  pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
  DBMS_OUTPUT.PUT_LINE('Named (p_min_graded=3)  : changed=' || v_changed || ', unchanged=' || v_unchanged);
  ROLLBACK;
END;
/

-- pr_course_report: positional, named, no argument
BEGIN
  pr_course_report('Computer Science');
  pr_course_report(p_department => 'English');
  pr_course_report;
END;
/


