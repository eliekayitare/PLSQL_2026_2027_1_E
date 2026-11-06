-- ============================================================
-- Assignment 4: The AUCA Registrar Module
-- Phase 2: Core Procedures
-- Author : Hornella Murerwa | ID: 28229
-- Branch : 28229_hornella_murerwa_assignment4
-- Database: XEPDB1, lecturer user
-- Run with: Run Script (F5) in SQL Developer, after 01 and 02.
-- None of these procedures COMMIT or ROLLBACK (R9): the calling
-- program decides whether to save or undo the work.
-- ============================================================


-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : writes one row into REGISTRAR_LOG
-- Params  : p_action     IN registrar_log.action%TYPE
--           p_student_id IN students.student_id%TYPE
--           p_course_id  IN courses.course_id%TYPE DEFAULT NULL
--           p_details    IN registrar_log.details%TYPE DEFAULT NULL
-- Rules   : R8, R9 (no COMMIT / ROLLBACK)
-- Author  : Hornella Murerwa | ID: 28229
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action (
  p_action     IN registrar_log.action%TYPE,
  p_student_id IN students.student_id%TYPE,
  p_course_id  IN courses.course_id%TYPE      DEFAULT NULL,
  p_details    IN registrar_log.details%TYPE  DEFAULT NULL
)
IS
BEGIN
  -- logged_by and logged_at are not listed: their column defaults
  -- (USER and SYSDATE) fill them in automatically (R8)
  INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
  VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details);
END pr_log_action;
/


-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : rounds a score to the nearest 0.5
-- Params  : p_score IN OUT enrollments.score%TYPE
--           (receives the raw score, hands back the rounded one)
-- Rules   : R5 (rounding part), R9
-- Author  : Hornella Murerwa | ID: 28229
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score (
  p_score IN OUT enrollments.score%TYPE
)
IS
BEGIN
  -- Double the score, round to a whole number, halve it again:
  -- 87.3 -> 174.6 -> 175 -> 87.5. A NULL score stays NULL.
  p_score := ROUND(p_score * 2) / 2;
END pr_round_score;
/

-- Test block (task 2.2): a variable holding 87.3 contains 87.5 after the call
SET SERVEROUTPUT ON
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
-- Purpose : enrolls a student in a course if fn_can_enroll allows it,
--           and logs the outcome either way
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_course_id  IN  courses.course_id%TYPE
--           p_message    OUT VARCHAR2
--           ('Enrolled: [name] in [code]' or 'Rejected: [reason]')
-- Rules   : R1-R4 (through fn_can_enroll), R8, R9 (no COMMIT / ROLLBACK)
-- Author  : Hornella Murerwa | ID: 28229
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
  -- All the rule checking lives in fn_can_enroll; it is not repeated here
  v_result := fn_can_enroll(p_student_id, p_course_id);

  IF v_result = 'OK' THEN
    -- New enrollment: today's date, Active, no grade or score yet
    INSERT INTO enrollments
           (enrollment_id, student_id, course_id, enrollment_date, grade, score, status)
    VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id,
            TRUNC(SYSDATE), NULL, NULL, 'Active');

    SELECT course_code
      INTO v_code
      FROM courses
     WHERE course_id = p_course_id;

    p_message := 'Enrolled: ' || fn_student_name(p_student_id) || ' in ' || v_code;
    pr_log_action('ENROLL', p_student_id, p_course_id, p_message);
  ELSE
    -- Nothing is inserted; the reason is logged and returned
    p_message := 'Rejected: ' || v_result;
    pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_result);
  END IF;
END pr_enroll_student;
/


-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : validates, rounds and stores a score and its letter grade
-- Params  : p_enrollment_id IN  enrollments.enrollment_id%TYPE
--           p_score         IN  enrollments.score%TYPE
--           p_message       OUT VARCHAR2
--           ('Score saved: 87.5 (B)' or a 'Rejected: ...' reason)
-- Rules   : R5, R6, R8, R9 (no COMMIT / ROLLBACK)
-- Author  : Hornella Murerwa | ID: 28229
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
  p_enrollment_id IN  enrollments.enrollment_id%TYPE,
  p_score         IN  enrollments.score%TYPE,
  p_message       OUT VARCHAR2
)
IS
  v_score   enrollments.score%TYPE;      -- local copy: pr_round_score needs an IN OUT variable
  v_grade   enrollments.grade%TYPE;
  v_old     enrollments.score%TYPE;
  v_student enrollments.student_id%TYPE;
  v_course  enrollments.course_id%TYPE;
BEGIN
  -- Collect the student, course and old score only so the log row is useful.
  -- If the enrollment does not exist the variables simply stay NULL;
  -- the real "not found" check is SQL%ROWCOUNT after the UPDATE below.
  BEGIN
    SELECT student_id, course_id, score
      INTO v_student, v_course, v_old
      FROM enrollments
     WHERE enrollment_id = p_enrollment_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      NULL;
  END;

  -- R5: a score must be between 0 and 100
  IF p_score IS NULL OR p_score NOT BETWEEN 0 AND 100 THEN
    p_message := 'Rejected: score must be between 0 and 100';
    pr_log_action('SCORE_REJECTED', v_student, v_course,
                  'Enrollment ' || p_enrollment_id || ': invalid score '
                  || NVL(TO_CHAR(p_score), 'NULL') || ', score unchanged');
  ELSE
    v_score := p_score;
    pr_round_score(v_score);                 -- R5: nearest 0.5
    v_grade := fn_letter_grade(v_score);     -- R6

    UPDATE enrollments
       SET score = v_score,
           grade = v_grade
     WHERE enrollment_id = p_enrollment_id;

    -- Must be checked straight after the UPDATE, before any other SQL runs
    IF SQL%ROWCOUNT = 0 THEN
      p_message := 'Rejected: enrollment not found';
      pr_log_action('SCORE_REJECTED', v_student, v_course,
                    'Enrollment ' || p_enrollment_id || ' not found');
    ELSE
      p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
      pr_log_action('SCORE', v_student, v_course,
                    'Enrollment ' || p_enrollment_id || ': old score '
                    || NVL(TO_CHAR(v_old), 'none') || ', new score ' || v_score);
    END IF;
  END IF;
END pr_record_score;
/


-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : recalculates one student's GPA from their graded scores
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_old_gpa    OUT students.gpa%TYPE  (GPA before the call)
--           p_new_gpa    OUT students.gpa%TYPE  (GPA after the call)
--           Both OUT values are NULL if the student does not exist.
-- Rules   : R7, R8, R9 (no COMMIT / ROLLBACK)
-- Author  : Hornella Murerwa | ID: 28229
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
  p_student_id IN  students.student_id%TYPE,
  p_old_gpa    OUT students.gpa%TYPE,
  p_new_gpa    OUT students.gpa%TYPE
)
IS
  c_divisor CONSTANT NUMBER := 25;     -- R7: average score / 25
  c_max_gpa CONSTANT NUMBER := 4.00;   -- R7: GPA is never above 4.00
  v_avg     NUMBER;
BEGIN
  SELECT gpa
    INTO p_old_gpa
    FROM students
   WHERE student_id = p_student_id;

  v_avg := fn_student_average(p_student_id);

  IF v_avg IS NULL THEN
    -- R7: nothing graded, so nothing changes and the current GPA comes back
    p_new_gpa := p_old_gpa;
  ELSE
    p_new_gpa := LEAST(ROUND(v_avg / c_divisor, 2), c_max_gpa);

    -- Only write and log when the value really changes
    IF p_old_gpa IS NULL OR p_new_gpa <> p_old_gpa THEN
      UPDATE students
         SET gpa = p_new_gpa
       WHERE student_id = p_student_id;

      pr_log_action('GPA_UPDATE', p_student_id,
                    p_details => 'GPA ' || NVL(TO_CHAR(p_old_gpa, 'FM0.00'), 'NULL')
                                 || ' -> ' || TO_CHAR(p_new_gpa, 'FM0.00'));
    END IF;
  END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    -- No such student: report NULL for both values and change nothing
    p_old_gpa := NULL;
    p_new_gpa := NULL;
END pr_recalculate_gpa;
/
