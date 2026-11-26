-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition (R10), student transcript and course report
-- Public  : tuition_for_credits, tuition_for_student,
--           student_transcript, course_report
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
CREATE OR REPLACE PACKAGE report_pkg AS
  FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER;
  FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER;
  PROCEDURE student_transcript (p_student_id IN NUMBER);
  PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL);
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS

  -- -----------------------------------------
  -- tuition_for_credits
  -- Purpose : tuition for a number of credits
  -- Params  : p_credits - number of credits
  -- Rules   : R10 (rate from reg_constants_pkg)
  -- -----------------------------------------
  FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  END tuition_for_credits;

  -- -----------------------------------------
  -- tuition_for_student
  -- Purpose : tuition over the student's Active enrollments
  -- Params  : p_student_id - student identifier
  -- Rules   : R10 (calls tuition_for_credits); 0 if no enrollments
  -- -----------------------------------------
  FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER IS
    v_credits NUMBER;
  BEGIN
    SELECT NVL(SUM(c.credits), 0)
    INTO   v_credits
    FROM   enrollments e
           JOIN courses c ON c.course_id = e.course_id
    WHERE  e.student_id = p_student_id
    AND    e.status     = reg_constants_pkg.c_enroll_active;

    RETURN tuition_for_credits(v_credits);
  END tuition_for_student;

  -- -----------------------------------------
  -- student_transcript
  -- Purpose : print one line per course, then GPA, credits, tuition
  -- Params  : p_student_id - student identifier
  -- Rules   : R6 grade, R10 tuition; cursor FOR loop
  -- -----------------------------------------
  PROCEDURE student_transcript (p_student_id IN NUMBER) IS
    v_credits NUMBER := 0;
    v_gpa     students.gpa%TYPE;
  BEGIN
    DBMS_OUTPUT.PUT_LINE('Transcript: ' || reg_util_pkg.student_name(p_student_id));

    FOR r IN (SELECT c.course_code, c.course_name, c.credits,
                     e.score, e.grade, e.status
              FROM   enrollments e
                     JOIN courses c ON c.course_id = e.course_id
              WHERE  e.student_id = p_student_id
              ORDER  BY c.course_code) LOOP
      DBMS_OUTPUT.PUT_LINE(r.course_code || ' | ' || r.course_name || ' | '
                           || r.credits || ' credits | '
                           || NVL(TO_CHAR(r.score, 'FM990.0'), 'Not graded')
                           || ' | ' || NVL(r.grade, '-'));
      IF r.status = reg_constants_pkg.c_enroll_active THEN
        v_credits := v_credits + r.credits;
      END IF;
    END LOOP;

    BEGIN
      SELECT gpa INTO v_gpa FROM students WHERE student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        v_gpa := NULL;
    END;

    DBMS_OUTPUT.PUT_LINE('GPA           : ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), '-'));
    DBMS_OUTPUT.PUT_LINE('Total credits : ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Tuition       : '
                         || reg_util_pkg.format_rwf(tuition_for_credits(v_credits)));
  END student_transcript;

  -- -----------------------------------------
  -- course_report
  -- Purpose : per course, seats left and grade distribution
  -- Params  : p_department - department name (NULL = all)
  -- Rules   : R3 seats, R6 grades; outer explicit cursor,
  --           inner cursor with a parameter
  -- -----------------------------------------
  PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL) IS
    CURSOR c_courses IS
      SELECT course_id, course_code, course_name
      FROM   courses
      WHERE  p_department IS NULL
      OR     UPPER(department) = UPPER(p_department)
      ORDER  BY course_code;

    CURSOR c_scores (p_course_id NUMBER) IS
      SELECT score
      FROM   enrollments
      WHERE  course_id = p_course_id;

    v_course  c_courses%ROWTYPE;
    v_score   enrollments.score%TYPE;
    v_a       NUMBER;
    v_b       NUMBER;
    v_c       NUMBER;
    v_d       NUMBER;
    v_f       NUMBER;
    v_ungraded NUMBER;
    v_letter  VARCHAR2(1);
  BEGIN
    OPEN c_courses;
    LOOP
      FETCH c_courses INTO v_course;
      EXIT WHEN c_courses%NOTFOUND;

      v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_ungraded := 0;

      OPEN c_scores(v_course.course_id);
      LOOP
        FETCH c_scores INTO v_score;
        EXIT WHEN c_scores%NOTFOUND;

        v_letter := reg_util_pkg.letter_grade(v_score);
        IF v_letter IS NULL THEN
          v_ungraded := v_ungraded + 1;
        ELSIF v_letter = 'A' THEN
          v_a := v_a + 1;
        ELSIF v_letter = 'B' THEN
          v_b := v_b + 1;
        ELSIF v_letter = 'C' THEN
          v_c := v_c + 1;
        ELSIF v_letter = 'D' THEN
          v_d := v_d + 1;
        ELSE
          v_f := v_f + 1;
        END IF;
      END LOOP;
      CLOSE c_scores;

      DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' | ' || v_course.course_name
                           || ' | Seats left: '
                           || reg_util_pkg.seats_left(v_course.course_id)
                           || ' | A=' || v_a || ' B=' || v_b || ' C=' || v_c
                           || ' D=' || v_d || ' F=' || v_f
                           || ' Ungraded=' || v_ungraded);
    END LOOP;
    CLOSE c_courses;
  END course_report;

END report_pkg;
/

-- -------------------------------------------
-- Tuition from report_pkg for students 1001 to 1010
-- (compare with the Phase 0 tuition baseline)
-- -------------------------------------------
SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id) AS full_name,
       report_pkg.tuition_for_student(s.student_id) AS tuition
FROM   students s
WHERE  s.student_id BETWEEN 1001 AND 1010
ORDER  BY s.student_id;
