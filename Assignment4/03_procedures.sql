-- Author: Ngarambe Owen Bruno | ID: 28038
-- Module 2 | CORE PROCEDURES

SET SERVEROUTPUT ON SIZE UNLIMITED;

-- PROCEDURE: pr_log_action
-- inserts one activity row in REGISTRAR_LOG
-- Params  = p_action IN, p_student_id IN,
--           p_course_id IN DEFAULT NULL,
--           p_details IN DEFAULT NULL
-- Returns = none
-- Rules   = R8, R9
CREATE OR REPLACE PROCEDURE pr_log_action(
  p_action     IN registrar_log.action%TYPE,
  p_student_id IN students.student_id%TYPE,
  p_course_id  IN courses.course_id%TYPE DEFAULT NULL,
  p_details    IN registrar_log.details%TYPE DEFAULT NULL
)
IS
BEGIN
  INSERT INTO registrar_log (
    log_id, action, student_id, course_id, details
  ) VALUES (
    registrar_log_seq.NEXTVAL,
    p_action,
    p_student_id,
    p_course_id,
    p_details
  );
END;
/

-- PROCEDURE: pr_round_score
-- rounds a score to the nearest 0.5
-- Params  = p_score IN OUT NUMBER
-- Returns = rounded value through p_score
-- Rules   = R5, R9
CREATE OR REPLACE PROCEDURE pr_round_score(
  p_score IN OUT NUMBER
)
IS
BEGIN
  p_score := ROUND(p_score * 2) / 2;
END;
/

-- Short test for the IN OUT parameter.
SET SERVEROUTPUT ON;
DECLARE
  l_score NUMBER := 87.3;
BEGIN
  pr_round_score(l_score);
  DBMS_OUTPUT.PUT_LINE('Rounded score: ' || l_score);
END;
/

-- PROCEDURE: pr_enroll_student
SET SERVEROUTPUT ON;

DECLARE
  l_message   VARCHAR2(200);
  l_course_id courses.course_id%TYPE;
BEGIN
  SELECT course_id
  INTO l_course_id
  FROM courses
  WHERE course_code = 'CS202';

  pr_enroll_student(1010, l_course_id, l_message);
  DBMS_OUTPUT.PUT_LINE(l_message);

  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/
-- enrolls a student after checking all rules
-- Params  = p_student_id IN, p_course_id IN,
--           p_message OUT VARCHAR2
-- Returns = result through p_message
-- Rules   = R1, R2, R3, R4, R8, R9
CREATE OR REPLACE PROCEDURE pr_enroll_student(
  p_student_id IN students.student_id%TYPE,
  p_course_id  IN courses.course_id%TYPE,
  p_message    OUT VARCHAR2
)
IS
  l_eligibility      VARCHAR2(30);
  l_course_code courses.course_code%TYPE;
BEGIN
  l_eligibility := fn_can_enroll(p_student_id, p_course_id);

  CASE
  WHEN l_eligibility = 'OK' THEN
    SELECT course_code
     INTO l_course_code
     FROM courses
     WHERE course_id = p_course_id;

    INSERT INTO enrollments (
      enrollment_id, student_id, course_id,
      enrollment_date, grade, score, status
    ) VALUES (
      enrollment_seq.NEXTVAL, p_student_id, p_course_id,
      SYSDATE, NULL, NULL, 'Active'
    );

    pr_log_action(
      p_action     => 'ENROLL',
      p_student_id => p_student_id,
      p_course_id  => p_course_id,
      p_details    => 'Student enrolled successfully'
    );

    p_message := 'Enrolled: ' || fn_student_name(p_student_id) ||
           ' in ' || l_course_code;
  ELSE
    pr_log_action(
      p_action     => 'ENROLL_REJECTED',
      p_student_id => p_student_id,
      p_course_id  => p_course_id,
      p_details    => l_eligibility
    );

    p_message := 'Rejected: ' || l_eligibility;
  END CASE;
EXCEPTION
  WHEN DUP_VAL_ON_INDEX THEN
    pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id,
           'ALREADY ENROLLED');
    p_message := 'Rejected: ALREADY ENROLLED';
  WHEN OTHERS THEN
    pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id,
           'DATABASE ERROR');
    p_message := 'Rejected: DATABASE ERROR';
END;
/

-- PROCEDURE: pr_record_score
-- validates, rounds and records an enrollment score
-- Params  = p_enrollment_id IN, p_score IN,
--           p_message OUT VARCHAR2
-- Returns = result through p_message
-- Rules   = R5, R6, R8, R9
CREATE OR REPLACE PROCEDURE pr_record_score(
  p_enrollment_id IN enrollments.enrollment_id%TYPE,
  p_score         IN NUMBER,
  p_message       OUT VARCHAR2
)
IS
  l_student_id enrollments.student_id%TYPE;
  l_course_id  enrollments.course_id%TYPE;
  l_old_score  enrollments.score%TYPE;
  l_new_score  enrollments.score%TYPE := p_score;
  l_grade      enrollments.grade%TYPE;
BEGIN
  SELECT MAX(student_id), MAX(course_id), MAX(score)
   INTO l_student_id, l_course_id, l_old_score
   FROM enrollments
   WHERE enrollment_id = p_enrollment_id;

  IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
    pr_log_action(
      'SCORE_REJECTED', l_student_id, l_course_id,
      'Enrollment ' || p_enrollment_id ||
      ': invalid score ' || NVL(TO_CHAR(p_score), 'NULL')
    );
    p_message := 'Rejected: score must be between 0 and 100';
    RETURN;
  END IF;

  pr_round_score(l_new_score);
  l_grade := fn_letter_grade(l_new_score);

  UPDATE enrollments
    SET score = l_new_score,
      grade = l_grade
   WHERE enrollment_id = p_enrollment_id;

  IF SQL%ROWCOUNT = 0 THEN
    pr_log_action(
      'SCORE_REJECTED', NULL, NULL,
      'Enrollment ' || p_enrollment_id || ' not found'
    );
    p_message := 'Rejected: enrollment not found';
    RETURN;
  END IF;
  pr_log_action(
    'SCORE', l_student_id, l_course_id,
    'Enrollment ' || p_enrollment_id || ': ' ||
    NVL(TO_CHAR(l_old_score), 'NULL') || ' -> ' || l_new_score
  );
  p_message := 'Score saved: ' || l_new_score ||
         ' (' || l_grade || ')';
END;
/

-- PROCEDURE: pr_recalculate_gpa
-- recalculates one student's GPA from graded scores
-- Params  = p_student_id IN, p_old_gpa OUT, p_new_gpa OUT
-- Returns = old and new GPA through OUT parameters
-- Rules   = R7, R8, R9
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa(
  p_student_id IN students.student_id%TYPE,
  p_old_gpa    OUT students.gpa%TYPE,
  p_new_gpa    OUT students.gpa%TYPE
)
IS
  l_mean_score NUMBER;
BEGIN
  SELECT gpa
   INTO p_old_gpa
   FROM students
   WHERE student_id = p_student_id;

  l_mean_score := fn_student_average(p_student_id);

  IF l_mean_score IS NULL THEN
    p_new_gpa := p_old_gpa;
    RETURN;
  END IF;

  p_new_gpa := LEAST(4, ROUND(l_mean_score / 25, 2));

  IF NVL(p_old_gpa, -1) <> NVL(p_new_gpa, -1) THEN
    UPDATE students
      SET gpa = p_new_gpa
     WHERE student_id = p_student_id;

    pr_log_action(
      p_action     => 'GPA_UPDATE',
      p_student_id => p_student_id,
      p_details    => 'GPA ' || NVL(TO_CHAR(p_old_gpa), 'NULL') ||
              ' -> ' || p_new_gpa
    );
  END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    p_old_gpa := NULL;
    p_new_gpa := NULL;
END;
/
SET SERVEROUTPUT ON;

DECLARE
  l_message       VARCHAR2(200);
  l_enrollment_id enrollments.enrollment_id%TYPE;
BEGIN
  SELECT MIN(enrollment_id)
  INTO l_enrollment_id
  FROM enrollments
  WHERE score IS NULL;

  pr_record_score(l_enrollment_id, 87.3, l_message);

  DBMS_OUTPUT.PUT_LINE('Enrollment: ' || l_enrollment_id);
  DBMS_OUTPUT.PUT_LINE(l_message);

  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/
SET SERVEROUTPUT ON;

DECLARE
  l_old_gpa students.gpa%TYPE;
  l_new_gpa students.gpa%TYPE;
BEGIN
  pr_recalculate_gpa(1050, l_old_gpa, l_new_gpa);

  DBMS_OUTPUT.PUT_LINE('Student: 1050');
  DBMS_OUTPUT.PUT_LINE('Old GPA: ' || l_old_gpa);
  DBMS_OUTPUT.PUT_LINE('New GPA: ' || l_new_gpa);

  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/
