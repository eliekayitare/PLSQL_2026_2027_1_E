-- ===========================================================
-- Script  : 03_procedures.sql   (Phase 2 - core procedures)
-- Author  : Barahira Shimwa Organ | ID: 28993
-- R9: no COMMIT / ROLLBACK anywhere in this file's procedures.
-- ===========================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : writes one row into REGISTRAR_LOG
-- Params  : p_action     IN registrar_log.action%TYPE
--           p_student_id IN registrar_log.student_id%TYPE
--           p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL
--           p_details    IN registrar_log.details%TYPE   DEFAULT NULL
-- Rules   : R8 (USER and SYSDATE come from the column defaults)
-- Author  : Barahira Shimwa Organ | ID: 28993
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action (
  p_action     IN registrar_log.action%TYPE,
  p_student_id IN registrar_log.student_id%TYPE,
  p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
  p_details    IN registrar_log.details%TYPE   DEFAULT NULL
)
IS
BEGIN
  INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
  VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
          SUBSTR(p_details, 1, 400));
END pr_log_action;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : rounds a score to the nearest 0.5 and returns it
--           in the same parameter
-- Params  : p_score IN OUT NUMBER
-- Rules   : R5
-- Author  : Barahira Shimwa Organ | ID: 28993
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score (
  p_score IN OUT NUMBER
)
IS
BEGIN
  p_score := ROUND(p_score * 2) / 2;   -- NULL stays NULL
END pr_round_score;
/

-- Short test block for pr_round_score (87.3 must become 87.5)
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
-- Purpose : enrolls a student in a course if fn_can_enroll says OK,
--           otherwise logs the rejection
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_course_id  IN  courses.course_id%TYPE
--           p_message    OUT VARCHAR2
-- Rules   : R1, R2, R3, R4 (through fn_can_enroll), R8, R9
-- Author  : Barahira Shimwa Organ | ID: 28993
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
  p_student_id IN  students.student_id%TYPE,
  p_course_id  IN  courses.course_id%TYPE,
  p_message    OUT VARCHAR2
)
IS
  v_code  courses.course_code%TYPE;
  v_reply VARCHAR2(40);
BEGIN
  v_reply := fn_can_enroll(p_student_id, p_course_id);

  IF v_reply = 'OK' THEN
    INSERT INTO enrollments (enrollment_id, student_id, course_id,
                             enrollment_date, grade, score, status)
    VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id,
            SYSDATE, NULL, NULL, 'Active');

    SELECT course_code INTO v_code
      FROM courses WHERE course_id = p_course_id;

    pr_log_action('ENROLL', p_student_id, p_course_id,
                  'Enrolled in ' || v_code);
    p_message := 'Enrolled: ' || fn_student_name(p_student_id)
                 || ' in ' || v_code;
  ELSE
    pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_reply);
    p_message := 'Rejected: ' || v_reply;
  END IF;
END pr_enroll_student;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : validates, rounds and stores a score and its letter grade
-- Params  : p_enrollment_id IN  enrollments.enrollment_id%TYPE
--           p_score         IN  enrollments.score%TYPE
--           p_message       OUT VARCHAR2
-- Rules   : R5, R6 (via fn_letter_grade), R8, R9
-- Author  : Barahira Shimwa Organ | ID: 28993
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
  p_enrollment_id IN  enrollments.enrollment_id%TYPE,
  p_score         IN  enrollments.score%TYPE,
  p_message       OUT VARCHAR2
)
IS
  v_score      NUMBER;
  v_old_score  enrollments.score%TYPE;
  v_student_id enrollments.student_id%TYPE;
  v_course_id  enrollments.course_id%TYPE;
  v_grade      enrollments.grade%TYPE;
BEGIN
  -- R5: range check (a NULL score is not a valid score either)
  IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
    pr_log_action('SCORE_REJECTED', NULL, NULL,
                  'Enrollment ' || p_enrollment_id || ': score '
                  || NVL(TO_CHAR(p_score), 'NULL') || ' is outside 0-100');
    p_message := 'Rejected: score must be between 0 and 100';
    RETURN;
  END IF;

  -- remember old values for the log (aggregates return NULL, no exception)
  SELECT MAX(score), MAX(student_id), MAX(course_id)
    INTO v_old_score, v_student_id, v_course_id
    FROM enrollments
   WHERE enrollment_id = p_enrollment_id;

  v_score := p_score;
  pr_round_score(v_score);
  v_grade := fn_letter_grade(v_score);

  UPDATE enrollments
     SET score = v_score,
         grade = v_grade
   WHERE enrollment_id = p_enrollment_id;

  IF SQL%ROWCOUNT = 0 THEN
    pr_log_action('SCORE_REJECTED', NULL, NULL,
                  'Enrollment ' || p_enrollment_id || ' not found');
    p_message := 'Rejected: enrollment ' || p_enrollment_id || ' not found';
  ELSE
    pr_log_action('SCORE', v_student_id, v_course_id,
                  'Enrollment ' || p_enrollment_id || ': old score '
                  || NVL(RTRIM(TO_CHAR(v_old_score, 'FM990.9'), '.'), 'none')
                  || ', new score '
                  || RTRIM(TO_CHAR(v_score, 'FM990.9'), '.'));
    p_message := 'Score saved: '
                 || RTRIM(TO_CHAR(v_score, 'FM990.9'), '.')
                 || ' (' || v_grade || ')';
  END IF;
END pr_record_score;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : recalculates one student's GPA from the average score
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_old_gpa    OUT students.gpa%TYPE
--           p_new_gpa    OUT students.gpa%TYPE
-- Rules   : R7, R8, R9 (uses fn_student_average)
-- Notes   : no graded course -> both OUT = current GPA, no change.
-- Author  : Barahira Shimwa Organ | ID: 28993
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
  p_student_id IN  students.student_id%TYPE,
  p_old_gpa    OUT students.gpa%TYPE,
  p_new_gpa    OUT students.gpa%TYPE
)
IS
  v_avg_score NUMBER;
  v_calc      NUMBER;
BEGIN
  BEGIN
    SELECT gpa INTO p_old_gpa
      FROM students WHERE student_id = p_student_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      p_old_gpa := NULL;
      p_new_gpa := NULL;
      RETURN;
  END;

  v_avg_score := fn_student_average(p_student_id);

  IF v_avg_score IS NULL THEN          -- nothing graded: leave GPA alone
    p_new_gpa := p_old_gpa;
    RETURN;
  END IF;

  v_calc := LEAST(4, ROUND(v_avg_score / 25, 2));   -- R7, capped at 4.00
  p_new_gpa := v_calc;

  IF p_old_gpa IS NULL OR p_old_gpa <> v_calc THEN
    UPDATE students SET gpa = v_calc WHERE student_id = p_student_id;
    pr_log_action('GPA_UPDATE', p_student_id, NULL,
                  'GPA ' || NVL(TO_CHAR(p_old_gpa, 'FM0.00'), 'none')
                  || ' -> ' || TO_CHAR(v_calc, 'FM0.00'));
  END IF;
END pr_recalculate_gpa;
/

PROMPT === Compilation errors (expect: no rows selected) ===
SELECT name, type, line, text FROM user_errors ORDER BY name, sequence;

PROMPT === Compile status of the Phase 2 procedures ===
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_type = 'PROCEDURE'
   AND object_name LIKE 'PR\_%' ESCAPE '\'
 ORDER BY object_name;
