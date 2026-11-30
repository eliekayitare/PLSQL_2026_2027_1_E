-- ============================================
-- PACKAGE : report_pkg
-- Purpose : tuition calculation, student transcript and
--           course report (R6, R10)
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report
-- Author  : Obay Eljinaid Benoof Abbas | ID: 28801
-- ============================================
CREATE OR REPLACE PACKAGE report_pkg AS

  FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;

  FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;

  PROCEDURE student_transcript(p_student_id IN NUMBER);

  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);

END report_pkg;
/

SHOW ERRORS












CREATE OR REPLACE PACKAGE BODY report_pkg AS

  -- ------------------------------------------------------------
  -- tuition_for_credits
  -- Purpose : credits multiplied by the tuition rate
  -- Params  : p_credits (IN NUMBER)
  -- Rules   : R10 (rate comes from reg_constants_pkg); no DML
  -- ------------------------------------------------------------
  FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  END tuition_for_credits;

  -- ------------------------------------------------------------
  -- tuition_for_student
  -- Purpose : tuition of a student over his Active enrollments
  -- Params  : p_student_id (IN NUMBER)
  -- Rules   : R10; returns 0 when there are no enrollments; no DML
  -- ------------------------------------------------------------
  FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
    v_credits NUMBER;
  BEGIN
    SELECT NVL(SUM(c.credits), 0)
    INTO   v_credits
    FROM   enrollments e
    JOIN   courses c ON c.course_id = e.course_id
    WHERE  e.student_id = p_student_id
    AND    e.status     = reg_constants_pkg.c_enrollment_active;

    RETURN tuition_for_credits(v_credits);
  END tuition_for_student;

  -- ------------------------------------------------------------
  -- student_transcript
  -- Purpose : print one line per course, then GPA, total credits
  --           and tuition
  -- Params  : p_student_id (IN NUMBER)
  -- Rules   : cursor FOR loop; R6 letter grade; R10 tuition
  -- ------------------------------------------------------------
  PROCEDURE student_transcript(p_student_id IN NUMBER) IS
    v_gpa     students.gpa%TYPE;
    v_credits NUMBER := 0;
  BEGIN
    BEGIN
      SELECT gpa INTO v_gpa
      FROM   students WHERE student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Student ' || p_student_id || ' not found');
        RETURN;
    END;

    DBMS_OUTPUT.PUT_LINE('Transcript: ' ||
                         reg_util_pkg.student_name(p_student_id) ||
                         ' (ID ' || p_student_id || ')');
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 70, '-'));

    FOR r IN (SELECT c.course_code, c.course_name, c.credits,
                     e.score, e.status
              FROM   enrollments e
              JOIN   courses c ON c.course_id = e.course_id
              WHERE  e.student_id = p_student_id
              ORDER BY c.course_code) LOOP

      DBMS_OUTPUT.PUT_LINE(
        RPAD(r.course_code, 8) ||
        RPAD(r.course_name, 32) ||
        RPAD(TO_CHAR(r.credits) || ' cr', 7) ||
        RPAD(NVL(TO_CHAR(r.score, 'FM990.0'), 'Not graded'), 12) ||
        NVL(reg_util_pkg.letter_grade(r.score), '-'));

      IF r.status = reg_constants_pkg.c_enrollment_active THEN
        v_credits := v_credits + NVL(r.credits, 0);
      END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(RPAD('-', 70, '-'));
    DBMS_OUTPUT.PUT_LINE('GPA           : ' ||
                         NVL(TO_CHAR(v_gpa, 'FM0.00'), 'n/a'));
    DBMS_OUTPUT.PUT_LINE('Total credits : ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Tuition       : ' ||
                         reg_util_pkg.format_rwf(tuition_for_credits(v_credits)));
  END student_transcript;

  -- ------------------------------------------------------------
  -- course_report
  -- Purpose : for each course of a department (all when NULL) print
  --           seats left and the grade distribution
  -- Params  : p_department (IN VARCHAR2 DEFAULT NULL)
  -- Rules   : explicit outer cursor (OPEN, FETCH, CLOSE), inner cursor
  --           with a parameter; grades from reg_util_pkg.letter_grade
  -- ------------------------------------------------------------
  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
    CURSOR c_courses IS
      SELECT course_id, course_code, course_name
      FROM   courses
      WHERE  p_department IS NULL
      OR     UPPER(department) = UPPER(TRIM(p_department))
      ORDER BY course_code;

    CURSOR c_scores(p_course_id NUMBER) IS
      SELECT score
      FROM   enrollments
      WHERE  course_id = p_course_id;

    v_course c_courses%ROWTYPE;
    v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER; v_ung NUMBER;
    v_grade VARCHAR2(2);
  BEGIN
    DBMS_OUTPUT.PUT_LINE('Course report: ' ||
                         NVL(p_department, 'All departments'));
    OPEN c_courses;
    LOOP
      FETCH c_courses INTO v_course;
      EXIT WHEN c_courses%NOTFOUND;

      v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_ung := 0;

      FOR s IN c_scores(v_course.course_id) LOOP
        v_grade := reg_util_pkg.letter_grade(s.score);
        IF    v_grade IS NULL THEN v_ung := v_ung + 1;
        ELSIF v_grade = 'A'   THEN v_a   := v_a + 1;
        ELSIF v_grade = 'B'   THEN v_b   := v_b + 1;
        ELSIF v_grade = 'C'   THEN v_c   := v_c + 1;
        ELSIF v_grade = 'D'   THEN v_d   := v_d + 1;
        ELSE                       v_f   := v_f + 1;
        END IF;
      END LOOP;

      DBMS_OUTPUT.PUT_LINE(
        RPAD(v_course.course_code, 8) ||
        RPAD(v_course.course_name, 30) ||
        'Seats left: ' ||
        RPAD(NVL(TO_CHAR(reg_util_pkg.seats_left(v_course.course_id)), '-'), 5) ||
        'A=' || v_a || ' B=' || v_b || ' C=' || v_c ||
        ' D=' || v_d || ' F=' || v_f || ' Ungraded=' || v_ung);
    END LOOP;
    CLOSE c_courses;
  END course_report;

END report_pkg;
/

SHOW ERRORS












SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REPORT_PKG'
ORDER BY object_type;











SELECT s.student_id,
       report_pkg.tuition_for_student(s.student_id) AS pkg_tuition,
       b.baseline_tuition,
       CASE WHEN report_pkg.tuition_for_student(s.student_id) = b.baseline_tuition
            THEN 'MATCH' ELSE 'DIFF' END            AS compare_result,
       report_pkg.tuition_for_credits(5)            AS tuition_5_credits
FROM   students s
JOIN  (SELECT st.student_id,
              NVL(SUM(c.credits), 0) * 150000 AS baseline_tuition
       FROM   students st
       LEFT JOIN enrollments e ON e.student_id = st.student_id
                              AND e.status = 'Active'
       LEFT JOIN courses c     ON c.course_id = e.course_id
       GROUP BY st.student_id) b ON b.student_id = s.student_id
WHERE  s.student_id BETWEEN 1001 AND 1010
ORDER BY s.student_id;




SET SERVEROUTPUT ON
BEGIN
  report_pkg.student_transcript(1001);
END;
/



SET SERVEROUTPUT ON
BEGIN
  report_pkg.course_report('Computer Science');
END;
/