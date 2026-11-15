
SET SERVEROUTPUT ON

--PHASE 2: Core Procedures

-- =========================================================================
-- PROCEDURE: pr_log_action
-- Purpose  : writes one row into REGISTRAR_LOG
--            (every other procedure uses it for logging)
-- Params   : p_action     IN registrar_log.action%TYPE
--            p_student_id IN registrar_log.student_id%TYPE
--            p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL
--            p_details    IN registrar_log.details%TYPE   DEFAULT NULL
-- Rules    : R8 (R9: no COMMIT / ROLLBACK)
-- Author   : Munyemana Umuhoza Delice Christella | ID: 28208
-- =============================================================================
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

-- ===================================================================
-- PROCEDURE: pr_round_score
-- Purpose  : rounds a score to the nearest 0.5
-- Params   : p_score IN OUT NUMBER
--            (receives the score, hands back the rounded score)
-- Rules    : R5 (R9: no COMMIT / ROLLBACK)
-- Author   : Munyemana Umuhoza Delice Christella | ID: 28208
-- ==================================================================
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

-- =======================================================================
-- PROCEDURE: pr_enroll_student
-- Purpose  : enrolls a student in a course if fn_can_enroll says 'OK';
--            otherwise inserts nothing and logs the rejection
-- Params   : p_student_id IN  students.student_id%TYPE
--            p_course_id  IN  courses.course_id%TYPE
--            p_message    OUT VARCHAR2
--            ('Enrolled: [student name] in [course code]'
--             or 'Rejected: [reason]')
-- Rules    : R1, R2, R3, R4 (through fn_can_enroll), R8, R9
-- Author   : Munyemana Umuhoza Delice Christella | ID: 28208
-- ======================================================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
  p_student_id IN  students.student_id%TYPE,
  p_course_id  IN  courses.course_id%TYPE,
  p_message    OUT VARCHAR2
)
IS
  c_ok            CONSTANT VARCHAR2(2)          := 'OK';
  c_active_status CONSTANT enrollments.status%TYPE := 'Active';

  v_result      VARCHAR2(30);
  v_course_code courses.course_code%TYPE;
BEGIN
  v_result := fn_can_enroll(p_student_id, p_course_id);

  IF v_result = c_ok THEN
    SELECT course_code
    INTO   v_course_code
    FROM   courses
    WHERE  course_id = p_course_id;

    INSERT INTO enrollments (enrollment_id, student_id, course_id,
                             enrollment_date, status)
    VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id,
            SYSDATE, c_active_status);

    p_message := 'Enrolled: ' || fn_student_name(p_student_id)
                 || ' in ' || v_course_code;
    pr_log_action('ENROLL', p_student_id, p_course_id, p_message);
  ELSE
    p_message := 'Rejected: ' || v_result;
    pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_result);
  END IF;
EXCEPTION
  WHEN DUP_VAL_ON_INDEX THEN
    p_message := 'Rejected: ALREADY ENROLLED';
    pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id,
                  'ALREADY ENROLLED');
END pr_enroll_student;
/

-- =========================================================================
-- PROCEDURE: pr_record_score
-- Purpose  : validates, rounds and stores a score and its letter grade
-- Params   : p_enrollment_id IN  enrollments.enrollment_id%TYPE
--            p_score         IN  enrollments.score%TYPE
--            p_message       OUT VARCHAR2
--            (e.g. 'Score saved: 87.5 (B)' or 'Rejected: ...')
-- Rules    : R5, R6 (through fn_letter_grade), R8, R9
-- Author   : Munyemana Umuhoza Delice Christella | ID: 28208
-- =========================================================================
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
  v_new_score  enrollments.score%TYPE;
  v_grade      VARCHAR2(2);
  v_rows       NUMBER;
BEGIN
  BEGIN
    SELECT student_id, course_id, score
    INTO   v_student_id, v_course_id, v_old_score
    FROM   enrollments
    WHERE  enrollment_id = p_enrollment_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      NULL;
  END;

  IF p_score IS NULL OR p_score < c_min_score OR p_score > c_max_score THEN
    p_message := 'Rejected: score must be between 0 and 100';
    pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                  'Enrollment ' || p_enrollment_id || ', invalid score: '
                  || NVL(TO_CHAR(p_score), 'NULL'));
    RETURN;
  END IF;

  v_new_score := p_score;
  pr_round_score(v_new_score);
  v_grade := fn_letter_grade(v_new_score);

  UPDATE enrollments
  SET    score = v_new_score,
         grade = v_grade
  WHERE  enrollment_id = p_enrollment_id;

  v_rows := SQL%ROWCOUNT;

  IF v_rows = 0 THEN
    p_message := 'Rejected: enrollment ' || p_enrollment_id || ' not found';
    pr_log_action('SCORE_REJECTED', NULL, NULL,
                  'Enrollment ' || p_enrollment_id || ' not found');
  ELSE
    p_message := 'Score saved: ' || RTRIM(TO_CHAR(v_new_score, 'FM990.9'), '.')
                 || ' (' || v_grade || ')';
    pr_log_action('SCORE', v_student_id, v_course_id,
                  'Enrollment ' || p_enrollment_id || ', old score: '
                  || NVL(TO_CHAR(v_old_score), 'NULL')
                  || ', new score: ' || TO_CHAR(v_new_score));
  END IF;
END pr_record_score;
/
-- =========================================================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose  : recalculates a student's GPA from the graded scores and
--            updates STUDENTS when the value changes
-- Params   : p_student_id IN  students.student_id%TYPE
--            p_old_gpa    OUT students.gpa%TYPE
--            p_new_gpa    OUT students.gpa%TYPE
--            (without any graded course both OUT parameters return the
--             current GPA and nothing changes)
-- Rules    : R7 (uses fn_student_average), R8, R9
-- Author   : Munyemana Umuhoza Delice Christella | ID: 28208
-- =========================================================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
  p_student_id IN  students.student_id%TYPE,
  p_old_gpa    OUT students.gpa%TYPE,
  p_new_gpa    OUT students.gpa%TYPE
)
IS
  c_score_divisor CONSTANT NUMBER := 25;
  c_max_gpa       CONSTANT NUMBER := 4.00;

  v_average NUMBER;
  v_gpa     students.gpa%TYPE;
BEGIN
  SELECT gpa
  INTO   p_old_gpa
  FROM   students
  WHERE  student_id = p_student_id;

  v_average := fn_student_average(p_student_id);

  
  IF v_average IS NULL THEN
    p_new_gpa := p_old_gpa;
    RETURN;
  END IF;

  
  v_gpa := LEAST(ROUND(v_average / c_score_divisor, 2), c_max_gpa);

  IF v_gpa <> NVL(p_old_gpa, -1) THEN
    UPDATE students
    SET    gpa = v_gpa
    WHERE  student_id = p_student_id;

    pr_log_action('GPA_UPDATE', p_student_id, NULL,
                  'Old GPA: ' || NVL(TO_CHAR(p_old_gpa), 'NULL')
                  || ', new GPA: ' || TO_CHAR(v_gpa));
  END IF;

  p_new_gpa := v_gpa;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    p_old_gpa := NULL;
    p_new_gpa := NULL;
END pr_recalculate_gpa;
/

-- =========================================================================
-- Tests 
-- =========================================================================

-- Test: pr_round_score (87.3 must become 87.5)
DECLARE
  v_score NUMBER := 87.3;
BEGIN
  DBMS_OUTPUT.PUT_LINE('Before: ' || v_score);
  pr_round_score(v_score);
  DBMS_OUTPUT.PUT_LINE('After : ' || v_score);
END;
/

-- Test: pr_enroll_student )
DECLARE
  v_student students.student_id%TYPE;
  v_course  courses.course_id%TYPE;
  v_message VARCHAR2(200);
BEGIN
  SELECT s.student_id, c.course_id
  INTO   v_student, v_course
  FROM   students s CROSS JOIN courses c
  WHERE  fn_can_enroll(s.student_id, c.course_id) = 'OK'
  AND    ROWNUM = 1;

  pr_enroll_student(v_student, v_course, v_message);
  DBMS_OUTPUT.PUT_LINE('Allowed pair : ' || v_message);

  pr_enroll_student(v_student, v_course, v_message);   
  DBMS_OUTPUT.PUT_LINE('Same again   : ' || v_message);

  pr_enroll_student(99999, v_course, v_message);
  DBMS_OUTPUT.PUT_LINE('Missing user : ' || v_message);
END;
/

-- Test: pr_record_score 
DECLARE
  v_enrollment enrollments.enrollment_id%TYPE;
  v_message    VARCHAR2(200);
BEGIN
  SELECT MIN(enrollment_id) INTO v_enrollment FROM enrollments;

  pr_record_score(v_enrollment, 87.3, v_message);
  DBMS_OUTPUT.PUT_LINE('87.3 -> ' || v_message);

  pr_record_score(v_enrollment, 105, v_message);
  DBMS_OUTPUT.PUT_LINE('105  -> ' || v_message);

  pr_record_score(999999, 50, v_message);
  DBMS_OUTPUT.PUT_LINE('ID 999999 -> ' || v_message);
END;
/

-- Test: pr_recalculate_gpa 
DECLARE
  v_old students.gpa%TYPE;
  v_new students.gpa%TYPE;
BEGIN
  pr_recalculate_gpa(1050, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('Student 1050: old GPA ' || v_old || ', new GPA ' || v_new);
END;
/


SELECT log_id, action, student_id, course_id, details, logged_by, logged_at
FROM   registrar_log
ORDER  BY log_id;
ROLLBACK;

