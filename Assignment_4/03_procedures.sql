-- =====================================================================
-- 03_procedures.sql  |  INSY 8311 - Assignment 4 - Phase 2
-- Core procedures. No COMMIT / ROLLBACK anywhere (R9).
-- =====================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200

-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : writes one row to REGISTRAR_LOG (user and time via defaults)
-- Params  : p_action     IN registrar_log.action%TYPE
--           p_student_id IN registrar_log.student_id%TYPE
--           p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL
--           p_details    IN registrar_log.details%TYPE   DEFAULT NULL
-- Rules   : R8, R9
-- Author  : [Your Name] | ID: [Your ID]
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action (
  p_action     IN registrar_log.action%TYPE,
  p_student_id IN registrar_log.student_id%TYPE,
  p_course_id  IN registrar_log.course_id%TYPE  DEFAULT NULL,
  p_details    IN registrar_log.details%TYPE    DEFAULT NULL
)
IS
BEGIN
  -- logged_by (USER) and logged_at (SYSDATE) come from the column defaults
  INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
  VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
          SUBSTR(p_details, 1, 400));
END pr_log_action;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : rounds a score to the nearest 0.5 and returns it in the
--           same parameter
-- Params  : p_score IN OUT NUMBER
-- Rules   : R5
-- Author  : [Your Name] | ID: [Your ID]
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score (
  p_score IN OUT NUMBER
)
IS
BEGIN
  IF p_score IS NOT NULL THEN
    p_score := ROUND(p_score * 2) / 2;
  END IF;
END pr_round_score;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : enrolls a student if fn_can_enroll says 'OK'; otherwise
--           rejects and logs the reason
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_course_id  IN  courses.course_id%TYPE
--           p_message    OUT VARCHAR2
-- Rules   : R1, R2, R3, R4 (through fn_can_enroll), R8, R9
-- Author  : [Your Name] | ID: [Your ID]
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
  p_student_id IN  students.student_id%TYPE,
  p_course_id  IN  courses.course_id%TYPE,
  p_message    OUT VARCHAR2
)
IS
  v_result VARCHAR2(30);
  v_code   courses.course_code%TYPE;
BEGIN
  v_result := fn_can_enroll(p_student_id, p_course_id);

  IF v_result = 'OK' THEN
    INSERT INTO enrollments
           (enrollment_id, student_id, course_id, enrollment_date, status, grade, score)
    VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE, 'Active', NULL, NULL);

    SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;

    p_message := 'Enrolled: ' || fn_student_name(p_student_id) || ' in ' || v_code;
    pr_log_action('ENROLL', p_student_id, p_course_id, p_message);
  ELSE
    p_message := 'Rejected: ' || v_result;
    pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_result);
  END IF;
EXCEPTION
  WHEN DUP_VAL_ON_INDEX THEN
    p_message := 'Rejected: ALREADY ENROLLED';
    pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, 'ALREADY ENROLLED');
END pr_enroll_student;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : validates, rounds and stores a score and its letter grade
-- Params  : p_enrollment_id IN  enrollments.enrollment_id%TYPE
--           p_score         IN  enrollments.score%TYPE
--           p_message       OUT VARCHAR2
-- Rules   : R5, R6 (via fn_letter_grade), R8, R9
-- Author  : [Your Name] | ID: [Your ID]
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
  p_enrollment_id IN  enrollments.enrollment_id%TYPE,
  p_score         IN  enrollments.score%TYPE,
  p_message       OUT VARCHAR2
)
IS
  v_score      enrollments.score%TYPE := p_score;
  v_old_score  enrollments.score%TYPE;
  v_student_id enrollments.student_id%TYPE;
  v_course_id  enrollments.course_id%TYPE;
  v_grade      enrollments.grade%TYPE;
BEGIN
  -- look up old score, student and course (for the log); may not exist
  BEGIN
    SELECT score, student_id, course_id
    INTO   v_old_score, v_student_id, v_course_id
    FROM   enrollments
    WHERE  enrollment_id = p_enrollment_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      NULL;  -- ids stay NULL; the UPDATE below will report ROWCOUNT = 0
  END;

  -- R5: range check
  IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
    p_message := 'Rejected: score must be between 0 and 100';
    pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                  'Enrollment ' || p_enrollment_id || ': invalid score ' || p_score);
    RETURN;
  END IF;

  pr_round_score(v_score);              -- R5: nearest 0.5
  v_grade := fn_letter_grade(v_score);  -- R6

  UPDATE enrollments
  SET    score = v_score,
         grade = v_grade
  WHERE  enrollment_id = p_enrollment_id;

  IF SQL%ROWCOUNT = 0 THEN
    p_message := 'Rejected: enrollment ' || p_enrollment_id || ' not found';
    pr_log_action('SCORE_REJECTED', NULL, NULL,
                  'Enrollment ' || p_enrollment_id || ' not found (score ' || p_score || ')');
  ELSE
    p_message := 'Score saved: '
                 || TRIM(TRAILING '.' FROM TO_CHAR(v_score, 'FM990.9'))
                 || ' (' || v_grade || ')';
    pr_log_action('SCORE', v_student_id, v_course_id,
                  'Enrollment ' || p_enrollment_id || ': old score='
                  || NVL(TO_CHAR(v_old_score), 'NULL') || ', new score=' || v_score);
  END IF;
END pr_record_score;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : recomputes a student's GPA from fn_student_average
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_old_gpa    OUT students.gpa%TYPE
--           p_new_gpa    OUT students.gpa%TYPE
-- Rules   : R7, R8, R9
-- Author  : [Your Name] | ID: [Your ID]
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
  p_student_id IN  students.student_id%TYPE,
  p_old_gpa    OUT students.gpa%TYPE,
  p_new_gpa    OUT students.gpa%TYPE
)
IS
  v_avg NUMBER;
BEGIN
  SELECT gpa INTO p_old_gpa FROM students WHERE student_id = p_student_id;

  v_avg := fn_student_average(p_student_id);

  IF v_avg IS NULL THEN
    -- nothing graded: nothing changes
    p_new_gpa := p_old_gpa;
  ELSE
    p_new_gpa := LEAST(ROUND(v_avg / 25, 2), 4.00);   -- R7

    IF p_old_gpa IS NULL OR p_new_gpa <> p_old_gpa THEN
      UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;
      pr_log_action('GPA_UPDATE', p_student_id, NULL,
                    'GPA ' || NVL(TO_CHAR(p_old_gpa), 'NULL') || ' -> ' || p_new_gpa);
    END IF;
  END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN   -- unknown student
    p_old_gpa := NULL;
    p_new_gpa := NULL;
END pr_recalculate_gpa;
/

SHOW ERRORS

-- ---------------------------------------------------------------------
-- 2.2 test block: 87.3 must become 87.5 after the call
-- ---------------------------------------------------------------------
DECLARE
  v_score NUMBER := 87.3;
BEGIN
  DBMS_OUTPUT.PUT_LINE('Before: ' || v_score);
  pr_round_score(v_score);
  DBMS_OUTPUT.PUT_LINE('After : ' || v_score);
END;
/
