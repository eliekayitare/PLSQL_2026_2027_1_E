-- Phase 2: Core procedures
-- Author : Nicolas Kavumbagu | ID: 28289

SET SERVEROUTPUT ON


-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : writes one row into REGISTRAR_LOG (the only place where the
--           log is written; every other procedure calls it)
-- Params : p_action     IN registrar_log.action%TYPE
--           p_student_id IN registrar_log.student_id%TYPE
--           p_course_id  IN registrar_log.course_id%TYPE  DEFAULT NULL
--           p_details    IN registrar_log.details%TYPE    DEFAULT NULL
-- Returns : (procedure - nothing)
-- Rules : R8, R9
-- Author : Nicolas Kavumbagu | ID: 28289
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action (
  p_action     IN registrar_log.action%TYPE,
  p_student_id IN registrar_log.student_id%TYPE,
  p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
  p_details    IN registrar_log.details%TYPE   DEFAULT NULL
)
IS
BEGIN
  INSERT INTO registrar_log (log_id, action, student_id, course_id, details, logged_by, logged_at)
  VALUES (registrar_log_seq.NEXTVAL,
          p_action,
          p_student_id,
          p_course_id,
          p_details,
          USER,
          SYSDATE);
END pr_log_action;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : rounds a score to the nearest 0.5 (87.3 -> 87.5, 91.2 -> 91)
-- Params : p_score IN OUT NUMBER  (value in, rounded value out)
-- Returns : (procedure - the result comes back in p_score)
-- Rules : R5, R9
-- Author : Nicolas Kavumbagu | ID: 28289
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score (
  p_score IN OUT NUMBER
)
IS
BEGIN
  p_score := ROUND(p_score * 2) / 2;   -- NULL stays NULL
END pr_round_score;
/

-- Test block: 87.3 must become 87.5
DECLARE
  v_score NUMBER := 87.3;
BEGIN
  DBMS_OUTPUT.PUT_LINE('Before: ' || v_score);
  pr_round_score(v_score);
  DBMS_OUTPUT.PUT_LINE('After : ' || v_score);
END;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : enrolls a student in a course if fn_can_enroll says 'OK';
--           otherwise inserts nothing. Both outcomes are logged.
-- Params : p_student_id IN  students.student_id%TYPE
--           p_course_id  IN  courses.course_id%TYPE
--           p_message    OUT VARCHAR2
--             'Enrolled: [student name] in [course code]'  or
--             'Rejected: [reason]'
-- Returns : (procedure - the result comes back in p_message)
-- Rules : R1, R2, R3, R4 (through fn_can_enroll), R8, R9
-- Author : Nicolas Kavumbagu | ID: 28289
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
  p_student_id IN  students.student_id%TYPE,
  p_course_id  IN  courses.course_id%TYPE,
  p_message    OUT VARCHAR2
)
IS
  v_verdict     VARCHAR2(30);
  v_course_code courses.course_code%TYPE;
  v_name        VARCHAR2(101);
BEGIN
  v_verdict := fn_can_enroll(p_student_id, p_course_id);

  IF v_verdict = 'OK' THEN
    INSERT INTO enrollments (enrollment_id, student_id, course_id,
                             enrollment_date, grade, score, status)
    VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id,
            TRUNC(SYSDATE), NULL, NULL, 'Active');

    SELECT course_code
    INTO   v_course_code
    FROM   courses
    WHERE  course_id = p_course_id;

    v_name := fn_student_name(p_student_id);
    p_message := 'Enrolled: ' || v_name || ' in ' || v_course_code;
    pr_log_action('ENROLL', p_student_id, p_course_id, p_message);
  ELSE
    p_message := 'Rejected: ' || v_verdict;
    pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_verdict);
  END IF;
END pr_enroll_student;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : validates a score, rounds it, stores score + letter grade on
--           an enrollment, and logs the change or the rejection
-- Params : p_enrollment_id IN  enrollments.enrollment_id%TYPE
--           p_score         IN  enrollments.score%TYPE
--           p_message       OUT VARCHAR2  (e.g. 'Score saved: 87.5 (B)')
-- Returns : (procedure - the result comes back in p_message)
-- Rules : R5 (range 0-100, nearest 0.5), R6 (via fn_letter_grade), R8, R9
-- Author : Nicolas Kavumbagu | ID: 28289
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
  p_enrollment_id IN  enrollments.enrollment_id%TYPE,
  p_score         IN  enrollments.score%TYPE,
  p_message       OUT VARCHAR2
)
IS
  c_min_score CONSTANT NUMBER := 0;
  c_max_score CONSTANT NUMBER := 100;

  v_score      NUMBER;
  v_grade      enrollments.grade%TYPE;
  v_old_score  enrollments.score%TYPE;
  v_student_id enrollments.student_id%TYPE;
  v_course_id  enrollments.course_id%TYPE;

  -- score as text without a trailing ".": 87.5 -> '87.5', 91 -> '91', 0.5 -> '0.5'
  FUNCTION f_txt (p_value IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN NVL(RTRIM(TO_CHAR(p_value, 'FM9990.9'), '.'), 'none');
  END f_txt;
BEGIN
  -- Old values for the log. Aggregates always return exactly one row, so an
  -- unknown enrollment gives NULLs and no exception.
  SELECT MAX(student_id), MAX(course_id), MAX(score)
  INTO   v_student_id, v_course_id, v_old_score
  FROM   enrollments
  WHERE  enrollment_id = p_enrollment_id;

  -- R5: the score must be between 0 and 100
  IF p_score IS NULL OR p_score < c_min_score OR p_score > c_max_score THEN
    p_message := 'Rejected: score must be between ' || c_min_score || ' and ' || c_max_score;
    pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                  'Enrollment ' || NVL(TO_CHAR(p_enrollment_id), 'NULL') ||
                  ': score ' || NVL(TO_CHAR(p_score), 'NULL') || ' is outside 0-100');
    RETURN;
  END IF;

  -- R5: round to the nearest 0.5, R6: letter grade
  v_score := p_score;
  pr_round_score(v_score);
  v_grade := fn_letter_grade(v_score);

  UPDATE enrollments
  SET    score = v_score,
         grade = v_grade
  WHERE  enrollment_id = p_enrollment_id;

  IF SQL%ROWCOUNT = 0 THEN
    p_message := 'Rejected: enrollment ' || NVL(TO_CHAR(p_enrollment_id), 'NULL') || ' not found';
    pr_log_action('SCORE_REJECTED', NULL, NULL,
                  'Enrollment ' || NVL(TO_CHAR(p_enrollment_id), 'NULL') || ' not found');
  ELSE
    p_message := 'Score saved: ' || f_txt(v_score) || ' (' || v_grade || ')';
    pr_log_action('SCORE', v_student_id, v_course_id,
                  'Enrollment ' || p_enrollment_id || ': old score ' || f_txt(v_old_score) ||
                  ', new score ' || f_txt(v_score) || ' (' || v_grade || ')');
  END IF;
END pr_record_score;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : recalculates a student's GPA from the graded scores
--           (GPA = average / 25, 2 decimals, maximum 4.00) and stores it
--           when it changed
-- Params : p_student_id IN  students.student_id%TYPE
--           p_old_gpa    OUT students.gpa%TYPE   (GPA before the call)
--           p_new_gpa    OUT students.gpa%TYPE   (GPA after the call)
--           Student without a graded course (or unknown student): both OUT
--           parameters return the current GPA and nothing changes.
-- Returns : (procedure - the result comes back in the OUT parameters)
-- Rules : R7 (via fn_student_average), R8 (GPA_UPDATE), R9
-- Author : Nicolas Kavumbagu | ID: 28289
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
  p_student_id IN  students.student_id%TYPE,
  p_old_gpa    OUT students.gpa%TYPE,
  p_new_gpa    OUT students.gpa%TYPE
)
IS
  c_divisor CONSTANT NUMBER := 25;   -- 100 points = 4.00
  c_max_gpa CONSTANT NUMBER := 4;

  v_average NUMBER;
  v_new_gpa students.gpa%TYPE;
BEGIN
  -- current GPA (stays NULL for an unknown student)
  BEGIN
    SELECT gpa
    INTO   p_old_gpa
    FROM   students
    WHERE  student_id = p_student_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      p_old_gpa := NULL;
      p_new_gpa := NULL;
      RETURN;
  END;

  v_average := fn_student_average(p_student_id);

  -- R7: only recalculate when something is graded
  IF v_average IS NULL THEN
    p_new_gpa := p_old_gpa;
    RETURN;
  END IF;

  v_new_gpa := LEAST(c_max_gpa, ROUND(v_average / c_divisor, 2));

  IF p_old_gpa IS NULL OR v_new_gpa <> p_old_gpa THEN
    UPDATE students
    SET    gpa = v_new_gpa
    WHERE  student_id = p_student_id;

    pr_log_action('GPA_UPDATE', p_student_id, NULL,
                  'GPA changed from ' || NVL(TO_CHAR(p_old_gpa, 'FM0.00'), 'none') ||
                  ' to ' || TO_CHAR(v_new_gpa, 'FM0.00') ||
                  ' (average score ' || TO_CHAR(v_average, 'FM990.00') || ')');
    p_new_gpa := v_new_gpa;
  ELSE
    p_new_gpa := p_old_gpa;
  END IF;
END pr_recalculate_gpa;
/
