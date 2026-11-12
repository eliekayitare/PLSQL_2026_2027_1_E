-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : writes one row into REGISTRAR_LOG
-- Params  : p_action     IN registrar_log.action%TYPE
--           p_student_id IN registrar_log.student_id%TYPE
--           p_course_id  IN registrar_log.course_id%TYPE  DEFAULT NULL
--           p_details    IN registrar_log.details%TYPE    DEFAULT NULL
-- Rules   : R8 (log with USER and SYSDATE), R9 (no COMMIT/ROLLBACK)
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action (
  p_action     IN registrar_log.action%TYPE,
  p_student_id IN registrar_log.student_id%TYPE,
  p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
  p_details    IN registrar_log.details%TYPE   DEFAULT NULL
)
IS
BEGIN
  INSERT INTO registrar_log
         (log_id, action, student_id, course_id, details, logged_by, logged_at)
  VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
          p_details, USER, SYSDATE);
END pr_log_action;
/
SET SERVEROUTPUT ON;

BEGIN
  pr_log_action('ENROLL', 1001, 101, 'test row 1');
  pr_log_action('GPA_UPDATE', 1001);
END;
/

SELECT log_id, action, student_id, course_id, details, logged_by,
       TO_CHAR(logged_at, 'DD-MON-YYYY HH24:MI') AS logged_at
FROM   registrar_log;

ROLLBACK;


-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : rounds a score to the nearest 0.5 and returns it
--           in the same parameter
-- Params  : p_score IN OUT enrollments.score%TYPE
-- Rules   : R5 (round to nearest 0.5), R9
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score (
  p_score IN OUT enrollments.score%TYPE
)
IS
BEGIN
  -- x2, round to whole number, /2  ->  nearest 0.5
  p_score := ROUND(p_score * 2) / 2;
END pr_round_score;
/

DECLARE
  v_score enrollments.score%TYPE;
BEGIN
  v_score := 87.3;
  DBMS_OUTPUT.PUT_LINE('Before: ' || v_score);
  pr_round_score(v_score);
  DBMS_OUTPUT.PUT_LINE('After : ' || v_score);

  v_score := 91.2;
  pr_round_score(v_score);
  DBMS_OUTPUT.PUT_LINE('91.2  -> ' || v_score);

  v_score := 76.75;
  pr_round_score(v_score);
  DBMS_OUTPUT.PUT_LINE('76.75 -> ' || v_score);
END;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : enrolls a student in a course if all rules pass,
--           otherwise rejects the request; logs both cases
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_course_id  IN  courses.course_id%TYPE
--           p_message    OUT VARCHAR2
-- Rules   : R1, R2, R3, R4 (via fn_can_enroll), R8 (via pr_log_action), R9
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
  p_student_id IN  students.student_id%TYPE,
  p_course_id  IN  courses.course_id%TYPE,
  p_message    OUT VARCHAR2
)
IS
  v_result      VARCHAR2(30);
  v_course_code courses.course_code%TYPE;
BEGIN
  v_result := fn_can_enroll(p_student_id, p_course_id);

  IF v_result = 'OK' THEN
    SELECT course_code
    INTO   v_course_code
    FROM   courses
    WHERE  course_id = p_course_id;

    INSERT INTO enrollments
           (enrollment_id, student_id, course_id, enrollment_date,
            grade, score, status)
    VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, TRUNC(SYSDATE),
            NULL, NULL, 'Active');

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
    pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, 'ALREADY ENROLLED');
END pr_enroll_student;
/

DECLARE
  v_msg VARCHAR2(200);
BEGIN
  pr_enroll_student(1010, 103, v_msg);  
  DBMS_OUTPUT.PUT_LINE(v_msg);

  pr_enroll_student(1001, 101, v_msg);  
  DBMS_OUTPUT.PUT_LINE(v_msg);

  pr_enroll_student(9999, 101, v_msg);   
  DBMS_OUTPUT.PUT_LINE(v_msg);
END;
/

SELECT action, student_id, course_id, details
FROM   registrar_log
ORDER BY log_id;

ROLLBACK;


-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : validates, rounds and saves a score + letter grade
--           for one enrollment; logs the result
-- Params  : p_enrollment_id IN  enrollments.enrollment_id%TYPE
--           p_score         IN  enrollments.score%TYPE
--           p_message       OUT VARCHAR2
-- Rules   : R5 (0-100, round via pr_round_score), R6 (fn_letter_grade),
--           R8 (via pr_log_action), R9
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
  p_enrollment_id IN  enrollments.enrollment_id%TYPE,
  p_score         IN  enrollments.score%TYPE,
  p_message       OUT VARCHAR2
)
IS
  v_student_id enrollments.student_id%TYPE;
  v_course_id  enrollments.course_id%TYPE;
  v_old_score  enrollments.score%TYPE;
  v_new_score  enrollments.score%TYPE;
  v_grade      enrollments.grade%TYPE;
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

  
  IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
    p_message := 'Rejected: score ' || NVL(TO_CHAR(p_score), 'NULL')
                 || ' is outside 0-100, score unchanged';
    pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                  'Enrollment ' || p_enrollment_id || ': invalid score '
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

  
  IF SQL%ROWCOUNT = 0 THEN
    p_message := 'Rejected: enrollment ' || p_enrollment_id || ' not found';
    pr_log_action('SCORE_REJECTED', NULL, NULL,
                  'Enrollment ' || p_enrollment_id || ' not found');
  ELSE
    p_message := 'Score saved: ' || v_new_score || ' (' || v_grade || ')';
    pr_log_action('SCORE', v_student_id, v_course_id,
                  'Enrollment ' || p_enrollment_id || ': old score '
                  || NVL(TO_CHAR(v_old_score), 'NULL')
                  || ', new score ' || v_new_score);
  END IF;
END pr_record_score;
/

DECLARE
  v_msg VARCHAR2(200);
BEGIN
  pr_record_score(3, 91.2, v_msg);     -- T9
  DBMS_OUTPUT.PUT_LINE('T9 : ' || v_msg);

  pr_record_score(5, 105, v_msg);      -- T10
  DBMS_OUTPUT.PUT_LINE('T10: ' || v_msg);

  pr_record_score(9999, 80, v_msg);    -- T11
  DBMS_OUTPUT.PUT_LINE('T11: ' || v_msg);
END;
/

SELECT enrollment_id, score, grade
FROM   enrollments
WHERE  enrollment_id IN (3, 5);

SELECT action, student_id, course_id, SUBSTR(details, 1, 60) AS details
FROM   registrar_log
ORDER BY log_id;

ROLLBACK;


-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : recalculates a student's GPA from graded scores (R7),
--           updates STUDENTS and logs only when the GPA changes
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_old_gpa    OUT students.gpa%TYPE
--           p_new_gpa    OUT students.gpa%TYPE
-- Rules   : R7 (uses fn_student_average), R8 (via pr_log_action), R9
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
  p_student_id IN  students.student_id%TYPE,
  p_old_gpa    OUT students.gpa%TYPE,
  p_new_gpa    OUT students.gpa%TYPE
)
IS
  v_avg NUMBER;
BEGIN
 
  SELECT gpa
  INTO   p_old_gpa
  FROM   students
  WHERE  student_id = p_student_id;

  v_avg := fn_student_average(p_student_id);

  
  IF v_avg IS NULL THEN
    p_new_gpa := p_old_gpa;
    RETURN;
  END IF;

  
  p_new_gpa := LEAST(ROUND(v_avg / 25, 2), 4);

  
  IF p_old_gpa IS NULL OR p_new_gpa <> p_old_gpa THEN
    UPDATE students
    SET    gpa = p_new_gpa
    WHERE  student_id = p_student_id;

    pr_log_action('GPA_UPDATE', p_student_id, NULL,
                  'Old GPA ' || NVL(TO_CHAR(p_old_gpa, 'FM0.00'), 'NULL')
                  || ', new GPA ' || TO_CHAR(p_new_gpa, 'FM0.00'));
  END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN

    p_old_gpa := NULL;
    p_new_gpa := NULL;
END pr_recalculate_gpa;
/

DECLARE
  v_msg     VARCHAR2(200);
  v_enr_id  enrollments.enrollment_id%TYPE;
  v_old     students.gpa%TYPE;
  v_new     students.gpa%TYPE;
BEGIN
  pr_enroll_student(1010, 103, v_msg);
  SELECT enrollment_id INTO v_enr_id
  FROM   enrollments
  WHERE  student_id = 1010 AND course_id = 103;
  pr_record_score(v_enr_id, 87.3, v_msg);
  DBMS_OUTPUT.PUT_LINE(v_msg);

  pr_record_score(3, 91.2, v_msg);
  DBMS_OUTPUT.PUT_LINE(v_msg);

  pr_recalculate_gpa(1001, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('1001: ' || TO_CHAR(v_old, 'FM0.00') || ' -> ' || TO_CHAR(v_new, 'FM0.00'));

  pr_recalculate_gpa(1010, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('1010: ' || TO_CHAR(v_old, 'FM0.00') || ' -> ' || TO_CHAR(v_new, 'FM0.00'));

  pr_recalculate_gpa(9999, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('9999: ' || NVL(TO_CHAR(v_old), 'NULL') || ' -> ' || NVL(TO_CHAR(v_new), 'NULL'));
END;
/

SELECT action, student_id, SUBSTR(details, 1, 60) AS details
FROM   registrar_log
WHERE  action = 'GPA_UPDATE'
ORDER BY log_id;
ROLLBACK;


SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('PR_LOG_ACTION','PR_ROUND_SCORE','PR_ENROLL_STUDENT',
                       'PR_RECORD_SCORE','PR_RECALCULATE_GPA')
ORDER BY object_name;