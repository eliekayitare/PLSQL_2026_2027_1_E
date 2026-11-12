SET SERVEROUTPUT ON;

-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : recalculates the GPA of every Active student who has
--           at least p_min_graded graded courses, and counts
--           how many GPAs changed and how many stayed the same
-- Params  : p_min_graded IN  NUMBER DEFAULT 1
--           p_changed    OUT NUMBER
--           p_unchanged  OUT NUMBER
-- Rules   : R1 (Active only), R7 (via pr_recalculate_gpa), R8, R9
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
  p_min_graded IN  NUMBER DEFAULT 1,
  p_changed    OUT NUMBER,
  p_unchanged  OUT NUMBER
)
IS
  v_old    students.gpa%TYPE;
  v_new    students.gpa%TYPE;
  v_graded NUMBER;
BEGIN
  p_changed   := 0;
  p_unchanged := 0;

  FOR r IN (SELECT student_id
            FROM   students
            WHERE  status = 'Active'
            ORDER BY student_id)
  LOOP
    SELECT COUNT(*)
    INTO   v_graded
    FROM   enrollments
    WHERE  student_id = r.student_id
    AND    score IS NOT NULL;

    IF v_graded >= p_min_graded THEN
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

DECLARE
  v_changed   NUMBER;
  v_unchanged NUMBER;
BEGIN
  pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
  DBMS_OUTPUT.PUT_LINE('Default (min 1 graded): changed = ' || v_changed
                       || ', unchanged = ' || v_unchanged);
  ROLLBACK;

  pr_recalculate_all_gpas(p_min_graded => 3,
                          p_changed    => v_changed,
                          p_unchanged  => v_unchanged);
  DBMS_OUTPUT.PUT_LINE('Named (min 3 graded) : changed = ' || v_changed
                       || ', unchanged = ' || v_unchanged);
  ROLLBACK;
END;
/

-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : prints a report per course (instructor, seats left,
--           graded count, average score, grade distribution)
--           and a total line for the department
-- Params  : p_department IN courses.department%TYPE DEFAULT NULL
--           (NULL means all departments)
-- Rules   : R3 (via fn_seats_left), R6 (via fn_letter_grade), R9
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
  p_department IN courses.department%TYPE DEFAULT NULL
)
IS
  CURSOR c_courses IS
    SELECT course_id, course_code, course_name, instructor
    FROM   courses
    WHERE  p_department IS NULL OR department = p_department
    ORDER BY course_code;

  CURSOR c_enrollments (p_course_id courses.course_id%TYPE) IS
    SELECT score
    FROM   enrollments
    WHERE  course_id = p_course_id;

  v_course    c_courses%ROWTYPE;
  v_graded    NUMBER;
  v_sum       NUMBER;
  v_a         NUMBER;
  v_b         NUMBER;
  v_c         NUMBER;
  v_d         NUMBER;
  v_f         NUMBER;
  v_t_courses NUMBER := 0;
  v_t_seats   NUMBER := 0;
  v_t_graded  NUMBER := 0;
  v_t_sum     NUMBER := 0;
  v_t_a       NUMBER := 0;
  v_t_b       NUMBER := 0;
  v_t_c       NUMBER := 0;
  v_t_d       NUMBER := 0;
  v_t_f       NUMBER := 0;
BEGIN
  DBMS_OUTPUT.PUT_LINE('==================================================');
  DBMS_OUTPUT.PUT_LINE('COURSE REPORT: ' || NVL(p_department, 'All departments'));
  DBMS_OUTPUT.PUT_LINE('==================================================');

  OPEN c_courses;
  LOOP
    FETCH c_courses INTO v_course;
    EXIT WHEN c_courses%NOTFOUND;

    v_graded := 0;
    v_sum    := 0;
    v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;

    FOR r IN c_enrollments(v_course.course_id) LOOP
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

    DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' - ' || v_course.course_name);
    DBMS_OUTPUT.PUT_LINE('  Instructor : ' || NVL(v_course.instructor, 'N/A'));
    DBMS_OUTPUT.PUT_LINE('  Seats left : ' || fn_seats_left(v_course.course_id));
    DBMS_OUTPUT.PUT_LINE('  Graded     : ' || v_graded);
    DBMS_OUTPUT.PUT_LINE('  Average    : ' ||
      CASE WHEN v_graded > 0 THEN TO_CHAR(ROUND(v_sum / v_graded, 2)) ELSE 'N/A' END);
    DBMS_OUTPUT.PUT_LINE('  Grades     : A=' || v_a || ' B=' || v_b || ' C=' || v_c
                         || ' D=' || v_d || ' F=' || v_f);
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');

    v_t_courses := v_t_courses + 1;
    v_t_seats   := v_t_seats + fn_seats_left(v_course.course_id);
    v_t_graded  := v_t_graded + v_graded;
    v_t_sum     := v_t_sum + v_sum;
    v_t_a := v_t_a + v_a;
    v_t_b := v_t_b + v_b;
    v_t_c := v_t_c + v_c;
    v_t_d := v_t_d + v_d;
    v_t_f := v_t_f + v_f;
  END LOOP;
  CLOSE c_courses;

  IF v_t_courses = 0 THEN
    DBMS_OUTPUT.PUT_LINE('No courses found for this department.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('DEPARTMENT TOTAL: ' || v_t_courses || ' courses, '
      || v_t_seats || ' seats left, ' || v_t_graded || ' graded, average '
      || CASE WHEN v_t_graded > 0 THEN TO_CHAR(ROUND(v_t_sum / v_t_graded, 2)) ELSE 'N/A' END
      || ', A=' || v_t_a || ' B=' || v_t_b || ' C=' || v_t_c
      || ' D=' || v_t_d || ' F=' || v_t_f);
  END IF;
  DBMS_OUTPUT.PUT_LINE('==================================================');
END pr_course_report;
/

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

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('PR_RECALCULATE_ALL_GPAS','PR_COURSE_REPORT')
ORDER BY object_name;