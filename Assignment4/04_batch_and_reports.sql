SET SERVEROUTPUT ON SIZE UNLIMITED

--PHASE 3 : Batch Processing and Reports with Cursors

-- ======================================================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose  : recalculates the GPA of every Active student who has at
--            least p_min_graded graded courses, and counts how many
--            GPAs changed and how many stayed the same
-- Params   : p_min_graded IN  NUMBER DEFAULT 1
--            p_changed    OUT NUMBER
--            p_unchanged  OUT NUMBER
-- Rules    : R1 (Active students only), R7 (through pr_recalculate_gpa),
--            R8 (logging through pr_recalculate_gpa), R9
-- Author   : Munyemana Umuhoza Delice Christella | ID: 28208
-- ======================================================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
  p_min_graded IN  NUMBER DEFAULT 1,
  p_changed    OUT NUMBER,
  p_unchanged  OUT NUMBER
)
IS
  c_active_status CONSTANT students.status%TYPE := 'Active';

  v_old_gpa students.gpa%TYPE;
  v_new_gpa students.gpa%TYPE;
BEGIN
  p_changed   := 0;
  p_unchanged := 0;

  FOR r_student IN (
    SELECT s.student_id,
           (SELECT COUNT(e.score)
            FROM   enrollments e
            WHERE  e.student_id = s.student_id) AS graded_courses
    FROM   students s
    WHERE  s.status = c_active_status
    ORDER  BY s.student_id
  ) LOOP
    IF r_student.graded_courses >= p_min_graded THEN
      pr_recalculate_gpa(r_student.student_id, v_old_gpa, v_new_gpa);

      IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
        p_changed := p_changed + 1;
      ELSE
        p_unchanged := p_unchanged + 1;
      END IF;
    END IF;
  END LOOP;
END pr_recalculate_all_gpas;
/

-- =======================================================================
-- PROCEDURE: pr_course_report
-- Purpose  : prints a report per course (instructor, seats left, number
--            graded, average score, grade distribution) and a total line
--            for the department
-- Params   : p_department IN courses.department%TYPE DEFAULT NULL
--            (NULL means all departments)
-- Rules    : R3 (seats left through fn_seats_left),
--            R6 (grades through fn_letter_grade), R9
-- Author   : Munyemana Umuhoza Delice Christella | ID: 28208
-- ========================================================================
CREATE OR REPLACE PROCEDURE pr_course_report (
  p_department IN courses.department%TYPE DEFAULT NULL
)
IS
  
  CURSOR c_courses (p_dept courses.department%TYPE) IS
    SELECT course_id, course_code, course_name, instructor
    FROM   courses
    WHERE  p_dept IS NULL
    OR     department = p_dept
    ORDER  BY course_code;


  CURSOR c_enrollments (p_course_id courses.course_id%TYPE) IS
    SELECT score
    FROM   enrollments
    WHERE  course_id = p_course_id;

  v_course c_courses%ROWTYPE;

  
  v_graded NUMBER;
  v_sum    NUMBER;
  v_a      NUMBER;
  v_b      NUMBER;
  v_c      NUMBER;
  v_d      NUMBER;
  v_f      NUMBER;

  
  v_tot_courses NUMBER := 0;
  v_tot_graded  NUMBER := 0;
  v_tot_sum     NUMBER := 0;
  v_tot_a       NUMBER := 0;
  v_tot_b       NUMBER := 0;
  v_tot_c       NUMBER := 0;
  v_tot_d       NUMBER := 0;
  v_tot_f       NUMBER := 0;
BEGIN
  DBMS_OUTPUT.PUT_LINE('===== Course report: ' || NVL(p_department, 'All departments') || ' =====');
                       

  OPEN c_courses(p_department);
  LOOP
    FETCH c_courses INTO v_course;
    EXIT WHEN c_courses%NOTFOUND;

    v_graded := 0;
    v_sum    := 0;
    v_a := 0;  v_b := 0;  v_c := 0;  v_d := 0;  v_f := 0;

    FOR r_enrollment IN c_enrollments(v_course.course_id) LOOP
      IF r_enrollment.score IS NOT NULL THEN
        v_graded := v_graded + 1;
        v_sum    := v_sum + r_enrollment.score;

        CASE fn_letter_grade(r_enrollment.score)
          WHEN 'A' THEN v_a := v_a + 1;
          WHEN 'B' THEN v_b := v_b + 1;
          WHEN 'C' THEN v_c := v_c + 1;
          WHEN 'D' THEN v_d := v_d + 1;
          ELSE          v_f := v_f + 1;
        END CASE;
      END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' - ' || v_course.course_name);
    DBMS_OUTPUT.PUT_LINE('   Instructor : ' || NVL(v_course.instructor, '-'));
    DBMS_OUTPUT.PUT_LINE('   Seats left : ' || fn_seats_left(v_course.course_id));
    DBMS_OUTPUT.PUT_LINE('   Graded     : ' || v_graded
                         || ' | Average: '
                         || CASE WHEN v_graded = 0 THEN 'n/a'
                                 ELSE TO_CHAR(ROUND(v_sum / v_graded, 2), 'FM990.00')
                            END);
    DBMS_OUTPUT.PUT_LINE('   Grades     : A=' || v_a || ' B=' || v_b
                         || ' C=' || v_c || ' D=' || v_d || ' F=' || v_f);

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

  DBMS_OUTPUT.PUT_LINE('-----------------------------------------------');
  DBMS_OUTPUT.PUT_LINE('Department total: ' || v_tot_courses || ' courses | '
                       || v_tot_graded || ' graded | Average: '
                       || CASE WHEN v_tot_graded = 0 THEN 'n/a'
                               ELSE TO_CHAR(ROUND(v_tot_sum / v_tot_graded, 2), 'FM990.00')
                          END
                       || ' | A=' || v_tot_a || ' B=' || v_tot_b
                       || ' C=' || v_tot_c || ' D=' || v_tot_d
                       || ' F=' || v_tot_f);
END pr_course_report;
/

-- =============================================================
-- Tests
-- =============================================================

-- Test: pr_recalculate_all_gpas, default value, then named notation.
DECLARE
  v_changed   NUMBER;
  v_unchanged NUMBER;
BEGIN
  
  pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
  DBMS_OUTPUT.PUT_LINE('Default (min 1 graded)  -> changed: ' || v_changed
                       || ', unchanged: ' || v_unchanged);
  ROLLBACK;


  pr_recalculate_all_gpas(p_min_graded => 3,
                          p_changed    => v_changed,
                          p_unchanged  => v_unchanged);
  DBMS_OUTPUT.PUT_LINE('Named (min 3 graded)    -> changed: ' || v_changed
                       || ', unchanged: ' || v_unchanged);
  ROLLBACK;
END;
/

-- Test: pr_course_report, positional notation
BEGIN
  pr_course_report('Computer Science');
END;
/

-- Test: pr_course_report, named notation
BEGIN
  pr_course_report(p_department => 'English');
END;
/

-- Test: pr_course_report, no argument (all departments)
BEGIN
  pr_course_report;
END;
/