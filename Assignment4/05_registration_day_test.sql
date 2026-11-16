-- Author: Ngarambe Owen Bruno | ID: 28038
-- Module 4 | REGISTRATION DAY TEST
-- All work is performed in one transaction and rolled back.

SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 220;
SET PAGESIZE 100;

-- TEST: Registration Day Integration Test
-- tests enrollment, scores, GPA, reporting and logging
-- Params  = none
-- Returns = DBMS_OUTPUT messages and SQL verification results
-- Rules   = R1 to R9
DECLARE
  l_outcome       VARCHAR2(200);
  l_enrollment_id enrollments.enrollment_id%TYPE;
  l_old_gpa       students.gpa%TYPE;
  l_new_gpa       students.gpa%TYPE;

  PROCEDURE check_score(
    test_number IN NUMBER,
    enrollment_key IN enrollments.enrollment_id%TYPE,
    submitted_score IN NUMBER
  ) IS
  BEGIN
    pr_record_score(enrollment_key, submitted_score, l_outcome);
    DBMS_OUTPUT.PUT_LINE('T' || test_number || ': ' || l_outcome);
  END;

  PROCEDURE check_gpa(test_number IN NUMBER, student_key IN students.student_id%TYPE) IS
  BEGIN
    pr_recalculate_gpa(student_key, l_old_gpa, l_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T' || test_number || ': Student ' || student_key ||
              ' GPA ' || l_old_gpa || ' -> ' || l_new_gpa);
  END;
BEGIN
  DBMS_OUTPUT.PUT_LINE('===== STEP 1: TEST CONDITIONS =====');

  UPDATE students
    SET status = 'Suspended'
   WHERE student_id = 1049;

  UPDATE courses
    SET max_students = 3
   WHERE course_id = 115;

  DBMS_OUTPUT.PUT_LINE('Student 1049 suspended and course 115 capacity set to 3');

  DBMS_OUTPUT.PUT_LINE(CHR(10) || '===== STEP 2: ENROLLMENT REQUESTS =====');

  FOR request_row IN (
    SELECT 1 AS test_no, 1010 AS student_id, 103 AS course_id FROM dual
    UNION ALL SELECT 2, 1001, 101 FROM dual
    UNION ALL SELECT 3, 1016, 110 FROM dual
    UNION ALL SELECT 4, 1049, 104 FROM dual
    UNION ALL SELECT 5, 1020, 115 FROM dual
    UNION ALL SELECT 6, 9999, 101 FROM dual
    UNION ALL SELECT 7, 1030, 999 FROM dual
  ) LOOP
    pr_enroll_student(
      request_row.student_id,
      request_row.course_id,
      l_outcome
    );
    DBMS_OUTPUT.PUT_LINE('T' || request_row.test_no || ': ' || l_outcome);
  END LOOP;

  DBMS_OUTPUT.PUT_LINE(CHR(10) || '===== STEP 3: SCORES =====');

  SELECT enrollment_id
   INTO l_enrollment_id
   FROM enrollments
   WHERE student_id = 1010
    AND course_id = 103
    AND status = 'Active';

  check_score(8, l_enrollment_id, 87.3);
  check_score(9, 3, 91.2);
  check_score(10, 5, 105);
  check_score(11, 9999, 80);

  DBMS_OUTPUT.PUT_LINE(CHR(10) || '===== STEP 4: GPA =====');

  check_gpa(12, 1001);
  check_gpa(13, 1010);

  DBMS_OUTPUT.PUT_LINE(CHR(10) || '===== STEP 5: COURSE REPORT =====');
  pr_course_report('Computer Science');
END;
/

PROMPT ===== STEP 6A: LOG COUNTS =====
SELECT action, COUNT(*) AS row_count
FROM registrar_log
GROUP BY action
ORDER BY action;

PROMPT ===== STEP 6B: OBJECT STATUS =====
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN (
  'FN_LETTER_GRADE',
  'FN_STUDENT_NAME',
  'FN_SEATS_LEFT',
  'FN_STUDENT_AVERAGE',
  'FN_CAN_ENROLL',
  'PR_LOG_ACTION',
  'PR_ROUND_SCORE',
  'PR_ENROLL_STUDENT',
  'PR_RECORD_SCORE',
  'PR_RECALCULATE_GPA',
  'PR_RECALCULATE_ALL_GPAS',
  'PR_COURSE_REPORT'
)
ORDER BY object_type, object_name;

PROMPT ===== STEP 7: ROLLBACK =====
ROLLBACK;

SELECT COUNT(*) AS enrollment_count_after_rollback
FROM enrollments;

SELECT COUNT(*) AS log_rows_after_rollback
FROM registrar_log;

