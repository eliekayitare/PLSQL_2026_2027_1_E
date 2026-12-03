-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition, student transcripts and course results
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report
-- Author  : Ngarambe Owen Bruno | ID: 28038
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED;
CREATE OR REPLACE PACKAGE report_pkg AS
  FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;
  FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;
  PROCEDURE student_transcript(p_student_id IN NUMBER);
  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
END report_pkg;
/
CREATE OR REPLACE PACKAGE BODY report_pkg AS
  -- Credits IN; returns tuition at the shared rate; R10.
  FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  END tuition_for_credits;

  -- Student ID IN; returns tuition for Active enrollments only; R10.
  FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
    l_credits NUMBER;
  BEGIN
    SELECT NVL(SUM(c.credits), 0) INTO l_credits
    FROM enrollments e JOIN courses c ON c.course_id = e.course_id
    WHERE e.student_id = p_student_id
      AND e.status = reg_constants_pkg.c_enrollment_active;
    RETURN tuition_for_credits(l_credits);
  END tuition_for_student;

  -- Student ID IN; prints all courses and Active-credit tuition; R6, R9-R10.
  PROCEDURE student_transcript(p_student_id IN NUMBER) IS
    l_gpa students.gpa%TYPE;
    l_credits NUMBER := 0;
    l_active_credits NUMBER := 0;
  BEGIN
    SELECT gpa INTO l_gpa FROM students WHERE student_id = p_student_id;
    DBMS_OUTPUT.PUT_LINE('===== TRANSCRIPT: ' ||
                        reg_util_pkg.student_name(p_student_id) || ' =====');
    FOR r IN (
      SELECT c.course_code, c.course_name, c.credits, e.score, e.status
      FROM enrollments e JOIN courses c ON c.course_id = e.course_id
      WHERE e.student_id = p_student_id ORDER BY c.course_code
    ) LOOP
      l_credits := l_credits + r.credits;
      IF r.status = reg_constants_pkg.c_enrollment_active THEN
        l_active_credits := l_active_credits + r.credits;
      END IF;
      DBMS_OUTPUT.PUT_LINE(r.course_code || ' | ' || r.course_name ||
        ' | Credits: ' || r.credits || ' | Score: ' ||
        NVL(TO_CHAR(r.score), 'Not graded') || ' | Grade: ' ||
        NVL(reg_util_pkg.letter_grade(r.score), '-'));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('GPA: ' || NVL(TO_CHAR(l_gpa, 'FM0.00'), 'N/A') ||
                        ' | Total credits: ' || l_credits ||
                        ' | Active credits: ' || l_active_credits);
    DBMS_OUTPUT.PUT_LINE('Tuition: ' ||
                        reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
  EXCEPTION WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('Student not found: ' || p_student_id);
  END student_transcript;

  -- Department IN (NULL = all); explicit outer/parameterized inner cursors; R3, R6, R9.
  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
    CURSOR course_list IS
      SELECT course_id, course_code, course_name, department FROM courses
      WHERE p_department IS NULL OR department = p_department
      ORDER BY department, course_code;
    CURSOR course_scores(p_course_id IN NUMBER) IS
      SELECT score FROM enrollments WHERE course_id = p_course_id;
    l_course course_list%ROWTYPE;
    l_a NUMBER;
    l_b NUMBER;
    l_c NUMBER;
    l_d NUMBER;
    l_f NUMBER;
    l_ungraded NUMBER;
    l_courses NUMBER := 0;
    l_enrollments NUMBER := 0;
  BEGIN
    DBMS_OUTPUT.PUT_LINE('===== COURSE REPORT: ' ||
                        NVL(p_department, 'ALL DEPARTMENTS') || ' =====');
    OPEN course_list;
    LOOP
      FETCH course_list INTO l_course;
      EXIT WHEN course_list%NOTFOUND;
      l_courses := l_courses + 1;
      l_a := 0; l_b := 0; l_c := 0; l_d := 0; l_f := 0; l_ungraded := 0;
      FOR r IN course_scores(l_course.course_id) LOOP
        l_enrollments := l_enrollments + 1;
        CASE reg_util_pkg.letter_grade(r.score)
          WHEN 'A' THEN l_a := l_a + 1;
          WHEN 'B' THEN l_b := l_b + 1;
          WHEN 'C' THEN l_c := l_c + 1;
          WHEN 'D' THEN l_d := l_d + 1;
          WHEN 'F' THEN l_f := l_f + 1;
          ELSE l_ungraded := l_ungraded + 1;
        END CASE;
      END LOOP;
      DBMS_OUTPUT.PUT_LINE(l_course.course_code || ' - ' || l_course.course_name ||
                          ' | Seats left: ' || reg_util_pkg.seats_left(l_course.course_id));
      DBMS_OUTPUT.PUT_LINE('A:' || l_a || ' B:' || l_b || ' C:' || l_c ||
                          ' D:' || l_d || ' F:' || l_f || ' Ungraded:' || l_ungraded);
    END LOOP;
    CLOSE course_list;
    DBMS_OUTPUT.PUT_LINE('Courses: ' || l_courses || ' | Enrollments: ' || l_enrollments);
  EXCEPTION WHEN OTHERS THEN
    IF course_list%ISOPEN THEN CLOSE course_list; END IF;
    RAISE;
  END course_report;
END report_pkg;
/
SHOW ERRORS PACKAGE report_pkg
SHOW ERRORS PACKAGE BODY report_pkg

-- Compare the package with the plain SQL tuition baseline, one student per row.
SELECT s.student_id, reg_util_pkg.student_name(s.student_id) AS student_name,
       NVL(SUM(c.credits), 0) * 150000 AS sql_tuition,
       report_pkg.tuition_for_student(s.student_id) AS package_tuition,
       report_pkg.tuition_for_student(s.student_id) -
         NVL(SUM(c.credits), 0) * 150000 AS difference
FROM students s LEFT JOIN enrollments e
  ON e.student_id = s.student_id AND e.status = 'Active'
LEFT JOIN courses c ON c.course_id = e.course_id
WHERE s.student_id BETWEEN 1001 AND 1010
GROUP BY s.student_id ORDER BY s.student_id;

BEGIN
  report_pkg.student_transcript(1001);
  report_pkg.student_transcript(1010);
  report_pkg.course_report('Computer Science');
  report_pkg.course_report(p_department => 'English');
  report_pkg.course_report;
END;
/
