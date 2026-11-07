-- Phase 3: Batch processing and reports with cursors
-- Author : Nicolas Kavumbagu | ID: 28289

SET SERVEROUTPUT ON


-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : recalculates the GPA of every Active student who has at least
--           p_min_graded graded courses, and counts what happened
-- Params : p_min_graded IN  NUMBER DEFAULT 1
--           p_changed    OUT NUMBER  (students whose GPA changed)
--           p_unchanged  OUT NUMBER  (students processed whose GPA stayed the same)
--           Students with fewer graded courses are skipped and not counted.
-- Returns : (procedure - the counts come back in the OUT parameters)
-- Rules : R1 (Active students only), R7 (via pr_recalculate_gpa), R8, R9
-- Author : Nicolas Kavumbagu | ID: 28289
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
                   (SELECT COUNT(*)
                    FROM   enrollments e
                    WHERE  e.student_id = s.student_id
                    AND    e.score IS NOT NULL) AS graded_courses
            FROM   students s
            WHERE  s.status = 'Active'
            ORDER  BY s.student_id)
  LOOP
    IF r.graded_courses >= NVL(p_min_graded, 1) THEN
      pr_recalculate_gpa(r.student_id, v_old_gpa, v_new_gpa);

      IF NVL(v_new_gpa, -1) <> NVL(v_old_gpa, -1) THEN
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
-- Purpose : prints a report per course (code, name, instructor, seats left,
--           graded count, average score, grade distribution) and a total
--           line for the department
-- Params : p_department IN VARCHAR2 DEFAULT NULL  (NULL = all departments)
-- Returns : (procedure - prints with DBMS_OUTPUT)
-- Rules : R3 (via fn_seats_left), R6 (via fn_letter_grade), R9
-- Author : Nicolas Kavumbagu | ID: 28289
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
  p_department IN VARCHAR2 DEFAULT NULL
)
IS
  -- outer cursor: the courses of the department (all courses when NULL)
  CURSOR c_courses IS
    SELECT course_id, course_code, course_name, instructor
    FROM   courses
    WHERE  p_department IS NULL
       OR  department = p_department
    ORDER  BY course_code;

  -- inner cursor with a parameter: the enrollments of one course
  CURSOR c_enroll (p_course_id courses.course_id%TYPE) IS
    SELECT enrollment_id, student_id, score
    FROM   enrollments
    WHERE  course_id = p_course_id
    ORDER  BY enrollment_id;

  v_course     c_courses%ROWTYPE;

  -- per course
  v_enrolled   NUMBER;
  v_graded     NUMBER;
  v_sum        NUMBER;
  v_a          NUMBER;
  v_b          NUMBER;
  v_c          NUMBER;
  v_d          NUMBER;
  v_f          NUMBER;

  -- department totals
  t_courses    NUMBER := 0;
  t_enrolled   NUMBER := 0;
  t_graded     NUMBER := 0;
  t_sum        NUMBER := 0;
  t_a          NUMBER := 0;
  t_b          NUMBER := 0;
  t_c          NUMBER := 0;
  t_d          NUMBER := 0;
  t_f          NUMBER := 0;

  FUNCTION f_avg (p_sum IN NUMBER, p_count IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE WHEN p_count = 0 THEN 'n/a'
                ELSE TO_CHAR(ROUND(p_sum / p_count, 2), 'FM990.00')
           END;
  END f_avg;
BEGIN
  DBMS_OUTPUT.PUT_LINE('=== COURSE REPORT - ' || NVL(p_department, 'ALL DEPARTMENTS') || ' ===');

  OPEN c_courses;
  LOOP
    FETCH c_courses INTO v_course;
    EXIT WHEN c_courses%NOTFOUND;

    v_enrolled := 0;  v_graded := 0;  v_sum := 0;
    v_a := 0;  v_b := 0;  v_c := 0;  v_d := 0;  v_f := 0;

    FOR r IN c_enroll(v_course.course_id) LOOP
      v_enrolled := v_enrolled + 1;

      IF r.score IS NOT NULL THEN
        v_graded := v_graded + 1;
        v_sum    := v_sum + r.score;

        CASE fn_letter_grade(r.score)
          WHEN 'A' THEN v_a := v_a + 1;
          WHEN 'B' THEN v_b := v_b + 1;
          WHEN 'C' THEN v_c := v_c + 1;
          WHEN 'D' THEN v_d := v_d + 1;
          ELSE          v_f := v_f + 1;
        END CASE;
      END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' - ' || v_course.course_name
                         || ' | Instructor: ' || v_course.instructor
                         || ' | Seats left: ' || fn_seats_left(v_course.course_id));
    DBMS_OUTPUT.PUT_LINE('    Enrollments: ' || v_enrolled
                         || ' | Graded: ' || v_graded
                         || ' | Average: ' || f_avg(v_sum, v_graded)
                         || ' | A=' || v_a || ' B=' || v_b || ' C=' || v_c
                         || ' D=' || v_d || ' F=' || v_f);

    t_courses  := t_courses + 1;
    t_enrolled := t_enrolled + v_enrolled;
    t_graded   := t_graded + v_graded;
    t_sum      := t_sum + v_sum;
    t_a := t_a + v_a;  t_b := t_b + v_b;  t_c := t_c + v_c;
    t_d := t_d + v_d;  t_f := t_f + v_f;
  END LOOP;
  CLOSE c_courses;

  IF t_courses = 0 THEN
    DBMS_OUTPUT.PUT_LINE('No courses found for department: ' || p_department);
  END IF;

  DBMS_OUTPUT.PUT_LINE('TOTAL ' || NVL(p_department, 'ALL DEPARTMENTS')
                       || ': ' || t_courses || ' course(s)'
                       || ' | Enrollments: ' || t_enrolled
                       || ' | Graded: ' || t_graded
                       || ' | Average: ' || f_avg(t_sum, t_graded)
                       || ' | A=' || t_a || ' B=' || t_b || ' C=' || t_c
                       || ' D=' || t_d || ' F=' || t_f);
  DBMS_OUTPUT.PUT_LINE(' ');
END pr_course_report;
/

-- Test 1: pr_recalculate_all_gpas
-- Call 1: default p_min_graded (named notation for the OUT parameters)
-- Call 2: named notation, p_min_graded => 3
DECLARE
  v_changed   NUMBER;
  v_unchanged NUMBER;
BEGIN
  pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
  DBMS_OUTPUT.PUT_LINE('Call 1 (default)      : changed = ' || v_changed || ', unchanged = ' || v_unchanged);
  ROLLBACK;

  pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
  DBMS_OUTPUT.PUT_LINE('Call 2 (p_min_graded => 3): changed = ' || v_changed || ', unchanged = ' || v_unchanged);
  ROLLBACK;
END;
/

-- Test 2: pr_course_report
BEGIN
  pr_course_report('Computer Science');          -- positional notation
  pr_course_report(p_department => 'English');   -- named notation
  pr_course_report;                              -- no argument
END;
/
