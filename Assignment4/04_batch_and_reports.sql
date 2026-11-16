-- Author: Ngarambe Owen Bruno | ID: 28038
-- Module 3 | BATCH PROCESSING AND REPORTS

SET SERVEROUTPUT ON SIZE UNLIMITED;

-- PROCEDURE: pr_recalculate_all_gpas
-- recalculates GPAs for eligible active students
-- Params  = p_min_graded IN NUMBER DEFAULT 1,
--           p_changed OUT NUMBER, p_unchanged OUT NUMBER
-- Returns = changed and unchanged counts through OUT parameters
-- Rules   = R7, R8, R9
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas(
  p_min_graded IN NUMBER DEFAULT 1,
  p_changed    OUT NUMBER,
  p_unchanged  OUT NUMBER
)
IS
  l_old_gpa students.gpa%TYPE;
  l_new_gpa students.gpa%TYPE;
  CURSOR eligible_students IS
    WITH graded_counts AS (
      SELECT student_id, COUNT(score) AS graded_count
      FROM enrollments
      GROUP BY student_id
    )
    SELECT s.student_id
    FROM students s
    LEFT JOIN graded_counts g ON g.student_id = s.student_id
    WHERE s.status = 'Active'
     AND NVL(g.graded_count, 0) >= p_min_graded
    ORDER BY s.student_id;
BEGIN
  p_changed := 0;
  p_unchanged := 0;

  FOR student_row IN eligible_students LOOP
    pr_recalculate_gpa(
      student_row.student_id,
      l_old_gpa,
      l_new_gpa
    );

    IF NVL(l_old_gpa, -1) <> NVL(l_new_gpa, -1) THEN
      p_changed := p_changed + 1;
    ELSE
      p_unchanged := p_unchanged + 1;
    END IF;
  END LOOP;
END;
/

-- Test default and named notation in one transaction.
SET SERVEROUTPUT ON;
DECLARE
  l_changed   NUMBER;
  l_unchanged NUMBER;
BEGIN
  pr_recalculate_all_gpas(
    p_changed   => l_changed,
    p_unchanged => l_unchanged
  );
  DBMS_OUTPUT.PUT_LINE('Default - changed: ' || l_changed ||
             ', unchanged: ' || l_unchanged);

  pr_recalculate_all_gpas(
    p_min_graded => 3,
    p_changed    => l_changed,
    p_unchanged  => l_unchanged
  );
  DBMS_OUTPUT.PUT_LINE('Minimum 3 - changed: ' || l_changed ||
             ', unchanged: ' || l_unchanged);

  ROLLBACK;
END;
/

-- PROCEDURE: pr_course_report
-- prints course performance for one or all departments
-- Params  = p_department IN VARCHAR2 DEFAULT NULL
-- Returns = DBMS_OUTPUT report
-- Rules   = R3, R6, R9
CREATE OR REPLACE PROCEDURE pr_course_report(
  p_department IN VARCHAR2 DEFAULT NULL
)
IS
  CURSOR courses_to_report IS
    SELECT course_id, course_code, course_name,
        instructor, department
     FROM courses
     WHERE p_department IS NULL
      OR department = p_department
     ORDER BY department, course_code;

  CURSOR course_scores(
    p_course_id IN courses.course_id%TYPE
  ) IS
    SELECT score
     FROM enrollments
     WHERE course_id = p_course_id
     ORDER BY enrollment_id;

  l_enrolled        NUMBER;
  l_graded          NUMBER;
  l_score_total     NUMBER;
  l_a_count         NUMBER;
  l_b_count         NUMBER;
  l_c_count         NUMBER;
  l_d_count         NUMBER;
  l_f_count         NUMBER;
  l_course_count    NUMBER := 0;
  l_total_enrolled  NUMBER := 0;
  l_total_graded    NUMBER := 0;
  l_grade           VARCHAR2(1);
BEGIN
  DBMS_OUTPUT.PUT_LINE('===== COURSE REPORT: ' ||
    NVL(p_department, 'ALL DEPARTMENTS') || ' =====');

  FOR l_course IN courses_to_report LOOP

    l_course_count := l_course_count + 1;
    l_enrolled := 0;
    l_graded := 0;
    l_score_total := 0;
    l_a_count := 0;
    l_b_count := 0;
    l_c_count := 0;
    l_d_count := 0;
    l_f_count := 0;

    FOR enrollment_row IN course_scores(l_course.course_id) LOOP
      l_enrolled := l_enrolled + 1;

      IF enrollment_row.score IS NOT NULL THEN
        l_graded := l_graded + 1;
        l_score_total := l_score_total + enrollment_row.score;
        l_grade := fn_letter_grade(enrollment_row.score);

        CASE l_grade
          WHEN 'A' THEN l_a_count := l_a_count + 1;
          WHEN 'B' THEN l_b_count := l_b_count + 1;
          WHEN 'C' THEN l_c_count := l_c_count + 1;
          WHEN 'D' THEN l_d_count := l_d_count + 1;
          WHEN 'F' THEN l_f_count := l_f_count + 1;
        END CASE;
      END IF;
    END LOOP;

    l_total_enrolled := l_total_enrolled + l_enrolled;
    l_total_graded := l_total_graded + l_graded;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || l_course.course_code ||
      ' - ' || l_course.course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || l_course.instructor ||
      ' | Seats left: ' || fn_seats_left(l_course.course_id));
    DBMS_OUTPUT.PUT_LINE('Enrolled: ' || l_enrolled ||
      ' | Graded: ' || l_graded ||
      ' | Average: ' ||
      CASE WHEN l_graded = 0 THEN 'N/A'
         ELSE TO_CHAR(ROUND(l_score_total / l_graded, 2), 'FM990.00')
      END);
    DBMS_OUTPUT.PUT_LINE('Grades - A:' || l_a_count ||
      ' B:' || l_b_count || ' C:' || l_c_count ||
      ' D:' || l_d_count || ' F:' || l_f_count);
  END LOOP;

  DBMS_OUTPUT.PUT_LINE(CHR(10) || 'Department total - Courses: ' ||
    l_course_count || ', Enrollments: ' || l_total_enrolled ||
    ', Graded: ' || l_total_graded);
END;
/

-- Positional notation.
BEGIN
  pr_course_report('Computer Science');
END;
/

-- Named notation.
BEGIN
  pr_course_report(p_department => 'English');
END;
/

-- Default parameter: all departments.
BEGIN
  pr_course_report;
END;
/

SET SERVEROUTPUT ON;

BEGIN
  pr_course_report('Computer Science');
END;
/

SET SERVEROUTPUT ON;

BEGIN
  pr_course_report(p_department => 'English');
END;
/
SET SERVEROUTPUT ON;

BEGIN
  pr_course_report;
END;
/
