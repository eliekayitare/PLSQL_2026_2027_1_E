-- ============================================================
-- Assignment 4: The AUCA Registrar Module
-- Script  : 03_procedures.sql   (Phase 2 - core procedures)
-- Course  : INSY 8311 - Database Development with PL/SQL
-- Author  : Samuella | ID: 28288
-- ============================================================

SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : writes one row into REGISTRAR_LOG with the database
--           user and the time (every other procedure logs through this one)
-- Params  : p_action     IN registrar_log.action%TYPE
--           p_student_id IN registrar_log.student_id%TYPE
--           p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL
--           p_details    IN registrar_log.details%TYPE   DEFAULT NULL
-- Rules   : R8, R9
-- Author  : Samuella | ID: 28288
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
  VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
          SUBSTR(p_details, 1, 400), USER, SYSDATE);
END pr_log_action;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : rounds a score to the nearest 0.5 and hands it back
--           in the same parameter (87.3 becomes 87.5)
-- Params  : p_score IN OUT NUMBER
-- Rules   : R5, R9
-- Author  : Samuella | ID: 28288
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

-- Short test block for pr_round_score: 87.3 must come back as 87.5
DECLARE
  v_score NUMBER := 87.3;
BEGIN
  DBMS_OUTPUT.PUT_LINE('Before pr_round_score: ' || v_score);
  pr_round_score(v_score);
  DBMS_OUTPUT.PUT_LINE('After  pr_round_score: ' || v_score);
END;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : enrolls a student in a course when fn_can_enroll says 'OK';
--           otherwise inserts nothing. Both outcomes are logged.
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_course_id  IN  courses.course_id%TYPE
--           p_message    OUT VARCHAR2
--                        'Enrolled: [student name] in [course code]'
--                        or 'Rejected: [reason]'
-- Rules   : R1, R2, R3, R4 (through fn_can_enroll), R8, R9
-- Author  : Samuella | ID: 28288
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
  p_student_id IN  students.student_id%TYPE,
  p_course_id  IN  courses.course_id%TYPE,
  p_message    OUT VARCHAR2
)
IS
  v_result VARCHAR2(50);
  v_code   courses.course_code%TYPE;
BEGIN
  v_result := fn_can_enroll(p_student_id, p_course_id);

  IF v_result = 'OK' THEN
    INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, grade, score, status)
    VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, TRUNC(SYSDATE), NULL, NULL, 'Active');

    SELECT course_code
    INTO   v_code
    FROM   courses
    WHERE  course_id = p_course_id;

    pr_log_action('ENROLL', p_student_id, p_course_id, 'Enrolled in ' || v_code);
    p_message := 'Enrolled: ' || fn_student_name(p_student_id) || ' in ' || v_code;
  ELSE
    pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_result);
    p_message := 'Rejected: ' || v_result;
  END IF;
EXCEPTION
  WHEN DUP_VAL_ON_INDEX THEN
    -- safety net for the UNIQUE (student_id, course_id) constraint
    pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, 'ALREADY ENROLLED');
    p_message := 'Rejected: ALREADY ENROLLED';
END pr_enroll_student;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : validates, rounds and stores a score and its letter grade
--           for one enrollment; logs the result
-- Params  : p_enrollment_id IN  enrollments.enrollment_id%TYPE
--           p_score         IN  enrollments.score%TYPE
--           p_message       OUT VARCHAR2
--                           e.g. 'Score saved: 87.5 (B)' or 'Rejected: ...'
-- Rules   : R5, R6, R8, R9
-- Author  : Samuella | ID: 28288
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
  p_enrollment_id IN  enrollments.enrollment_id%TYPE,
  p_score         IN  enrollments.score%TYPE,
  p_message       OUT VARCHAR2
)
IS
  c_min_score CONSTANT NUMBER := 0;
  c_max_score CONSTANT NUMBER := 100;

  v_student_id enrollments.student_id%TYPE;
  v_course_id  enrollments.course_id%TYPE;
  v_old_score  enrollments.score%TYPE;
  v_score      NUMBER;
  v_grade      enrollments.grade%TYPE;
  v_old_txt    VARCHAR2(20);
  v_new_txt    VARCHAR2(20);
  v_found      BOOLEAN := FALSE;
BEGIN
  -- Current values: used for the log only this stays NULL if the enrollment does not exist
  BEGIN
    SELECT student_id, course_id, score
    INTO   v_student_id, v_course_id, v_old_score
    FROM   enrollments
    WHERE  enrollment_id = p_enrollment_id;

    v_found := TRUE;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      NULL;
  END;

  -- R5: the score must be between 0 and 100
  IF p_score IS NULL OR p_score < c_min_score OR p_score > c_max_score THEN
    pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                  'Enrollment ' || p_enrollment_id || ': score '
                  || NVL(TO_CHAR(p_score), 'NULL') || ' is outside 0 to 100');
    IF v_found THEN
      p_message := 'Rejected: score must be between 0 and 100 (score unchanged)';
    ELSE
      p_message := 'Rejected: score must be between 0 and 100; enrollment '
                   || p_enrollment_id || ' not found';
    END IF;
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

  -- SQL%ROWCOUNT must be read right after the UPDATE
  IF SQL%ROWCOUNT = 0 THEN
    pr_log_action('SCORE_REJECTED', NULL, NULL,
                  'Enrollment ' || p_enrollment_id || ' not found');
    p_message := 'Rejected: enrollment ' || p_enrollment_id || ' not found';
  ELSE
    -- the format shows 91 (not 91.) and 0.5 (not .5)
    v_new_txt := RTRIM(TO_CHAR(v_score, 'FM990.9'), '.,');
    v_old_txt := NVL(RTRIM(TO_CHAR(v_old_score, 'FM990.99'), '.,'), 'none');

    pr_log_action('SCORE', v_student_id, v_course_id,
                  'Enrollment ' || p_enrollment_id || ': score '
                  || v_old_txt || ' -> ' || v_new_txt || ' (' || v_grade || ')');
    p_message := 'Score saved: ' || v_new_txt || ' (' || v_grade || ')';
  END IF;
END pr_record_score;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : recalculates the GPA of one student:
--           average of graded scores / 25, 2 decimals, never above 4.00.
--           Nothing changes when the student has no graded course.
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_old_gpa    OUT students.gpa%TYPE  (GPA before the call)
--           p_new_gpa    OUT students.gpa%TYPE  (GPA after the call)
-- Rules   : R7, R8, R9
-- Author  : Samuella | ID: 28288
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
  p_student_id IN  students.student_id%TYPE,
  p_old_gpa    OUT students.gpa%TYPE,
  p_new_gpa    OUT students.gpa%TYPE
)
IS
  c_points_divisor CONSTANT NUMBER := 25;
  c_max_gpa        CONSTANT NUMBER := 4;

  v_average NUMBER;
  v_gpa     NUMBER;
BEGIN
  -- current GPA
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

  -- R7: only when at least one course is graded
  IF v_average IS NULL THEN
    p_new_gpa := p_old_gpa;
    RETURN;
  END IF;

  v_gpa     := LEAST(ROUND(v_average / c_points_divisor, 2), c_max_gpa);
  p_new_gpa := v_gpa;

  IF p_old_gpa IS NULL OR v_gpa <> p_old_gpa THEN
    UPDATE students
    SET    gpa = v_gpa
    WHERE  student_id = p_student_id;

    pr_log_action('GPA_UPDATE', p_student_id, NULL,
                  'GPA ' || NVL(TO_CHAR(p_old_gpa, 'FM0.00'), 'none')
                  || ' -> ' || TO_CHAR(v_gpa, 'FM0.00'));
  END IF;
END pr_recalculate_gpa;
/
