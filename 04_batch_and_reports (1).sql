-- ===========================================================
-- Script  : 04_batch_and_reports.sql   (Phase 3 - cursors)
-- Author  : Barahira Shimwa Organ | ID: 28993
-- ===========================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : recalculates the GPA of every Active student who has at
--           least p_min_graded graded courses, and counts the results
-- Params  : p_min_graded IN  NUMBER DEFAULT 1
--           p_changed    OUT NUMBER   (GPAs that changed)
--           p_unchanged  OUT NUMBER   (GPAs that stayed the same)
-- Rules   : R7, R8, R9 (calls pr_recalculate_gpa; no COMMIT)
-- Author  : Barahira Shimwa Organ | ID: 28993
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
  p_min_graded IN  NUMBER DEFAULT 1,
  p_changed    OUT NUMBER,
  p_unchanged  OUT NUMBER
)
IS
  v_old students.gpa%TYPE;
  v_new students.gpa%TYPE;
BEGIN
  p_changed   := 0;
  p_unchanged := 0;

  FOR r IN (SELECT s.student_id,
                   (SELECT COUNT(*) FROM enrollments e
                     WHERE e.student_id = s.student_id
                       AND e.score IS NOT NULL) AS graded_count
              FROM students s
             WHERE s.status = 'Active'
             ORDER BY s.student_id)
  LOOP
    IF r.graded_count >= p_min_graded THEN
      pr_recalculate_gpa(r.student_id, v_old, v_new);
      IF NVL(v_old, -1) <> NVL(v_new, -1) THEN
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
-- Purpose : prints, per course, instructor, seats left, number graded,
--           average score and grade distribution, then a total line
-- Params  : p_department IN VARCHAR2 DEFAULT NULL (NULL = all departments)
-- Rules   : R3 (fn_seats_left), R6 (fn_letter_grade); read-only
-- Author  : Barahira Shimwa Organ | ID: 28993
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
  p_department IN VARCHAR2 DEFAULT NULL
)
IS
  -- outer cursor: courses of the department (all when p_department is NULL)
  CURSOR c_courses IS
    SELECT course_id, course_code, course_name, instructor
      FROM courses
     WHERE p_department IS NULL
        OR department = p_department
     ORDER BY course_code;

  -- inner cursor with a parameter: enrollments of one course
  CURSOR c_enr (p_course_id courses.course_id%TYPE) IS
    SELECT score
      FROM enrollments
     WHERE course_id = p_course_id;

  v_course    c_courses%ROWTYPE;
  v_enr       c_enr%ROWTYPE;

  v_graded    NUMBER;
  v_sum       NUMBER;
  v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;

  v_courses_total NUMBER := 0;
  v_graded_total  NUMBER := 0;
  v_sum_total     NUMBER := 0;
BEGIN
  DBMS_OUTPUT.PUT_LINE('===== COURSE REPORT: '
                       || NVL(p_department, 'ALL DEPARTMENTS') || ' =====');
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

    v_courses_total := v_courses_total + 1;
    v_graded_total  := v_graded_total + v_graded;
    v_sum_total     := v_sum_total + v_sum;

    DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' - ' || v_course.course_name
        || ' | Instructor: ' || v_course.instructor
        || ' | Seats left: ' || fn_seats_left(v_course.course_id));
    DBMS_OUTPUT.PUT_LINE('    Graded: ' || v_graded
        || ' | Average: '
        || CASE WHEN v_graded = 0 THEN 'n/a'
                ELSE TO_CHAR(ROUND(v_sum / v_graded, 2), 'FM990.00') END
        || ' | A=' || v_a || ' B=' || v_b || ' C=' || v_c
        || ' D=' || v_d || ' F=' || v_f);
  END LOOP;
  CLOSE c_courses;

  IF v_courses_total = 0 THEN
    DBMS_OUTPUT.PUT_LINE('No courses found for department: ' || p_department);
  END IF;

  DBMS_OUTPUT.PUT_LINE('TOTAL ' || NVL(p_department, 'ALL DEPARTMENTS')
      || ': ' || v_courses_total || ' courses, ' || v_graded_total
      || ' graded, average '
      || CASE WHEN v_graded_total = 0 THEN 'n/a'
              ELSE TO_CHAR(ROUND(v_sum_total / v_graded_total, 2), 'FM990.00') END);
END pr_course_report;
/

PROMPT === Compilation errors (expect: no rows selected) ===
SELECT name, type, line, text FROM user_errors ORDER BY name, sequence;

-- ---------- Demonstration (changes are undone with ROLLBACK, R9) ----------
DECLARE
  v_changed   NUMBER;
  v_unchanged NUMBER;
BEGIN
  -- 1) default parameter (p_min_graded = 1), positional OUT parameters
  pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
  DBMS_OUTPUT.PUT_LINE('Default (min 1 graded): changed=' || v_changed
                       || ', unchanged=' || v_unchanged);
  ROLLBACK;   -- the caller decides (R9): keep the baseline data intact

  -- 2) named notation, at least 3 graded courses
  pr_recalculate_all_gpas(p_min_graded => 3,
                          p_changed    => v_changed,
                          p_unchanged  => v_unchanged);
  DBMS_OUTPUT.PUT_LINE('Named (p_min_graded => 3): changed=' || v_changed
                       || ', unchanged=' || v_unchanged);
  ROLLBACK;
END;
/

BEGIN pr_course_report('Computer Science'); END;
/
BEGIN pr_course_report(p_department => 'English'); END;
/
BEGIN pr_course_report; END;
/
