-- =====================================================================
-- INSY 8311 - Assignment 4 : AUCA Registrar Module
-- Script  : 05_registration_day_test.sql   (Phase 4 - integration test)
-- Purpose : simulates a busy Registration Day in ONE transaction that ends
--           with ROLLBACK, so the test can be repeated with the same result
-- Run as  : lecturer user in XEPDB1, after 04_batch_and_reports.sql
-- Author  : [Your Name] | ID: [Your ID]
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

DECLARE
  v_msg          VARCHAR2(200);
  v_base_log_id  NUMBER;          -- highest log_id before the test starts
  v_enr_id       enrollments.enrollment_id%TYPE;
  v_old_gpa      students.gpa%TYPE;
  v_new_gpa      students.gpa%TYPE;
  v_count        NUMBER;
  v_invalid      NUMBER;
  v_test         PLS_INTEGER := 0;
BEGIN
  -- remember where the log stands, to count only the rows of this run
  SELECT NVL(MAX(log_id), 0) INTO v_base_log_id FROM registrar_log;

  ------------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('STEP 1 - Test conditions');
  ------------------------------------------------------------------
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
  UPDATE courses  SET max_students = 3     WHERE course_id  = 115;
  DBMS_OUTPUT.PUT_LINE('  Student 1049 -> Suspended; course 115 max_students -> 3');

  ------------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('STEP 2 - Enrollment requests (T1 to T7)');
  ------------------------------------------------------------------
  FOR req IN (SELECT 1 AS req_no, 1010 AS student_id, 103 AS course_id FROM dual UNION ALL
              SELECT 2, 1001, 101 FROM dual UNION ALL
              SELECT 3, 1016, 110 FROM dual UNION ALL
              SELECT 4, 1049, 104 FROM dual UNION ALL
              SELECT 5, 1020, 115 FROM dual UNION ALL
              SELECT 6, 9999, 101 FROM dual UNION ALL
              SELECT 7, 1030, 999 FROM dual
              ORDER  BY req_no)
  LOOP
    pr_enroll_student(req.student_id, req.course_id, v_msg);
    DBMS_OUTPUT.PUT_LINE('  T' || req.req_no || ': enroll ' || req.student_id ||
                         ' in ' || req.course_id || ' -> ' || v_msg);
  END LOOP;

  ------------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('STEP 3 - Scores (T8 to T11)');
  ------------------------------------------------------------------
  -- the new enrollment of student 1010 in course 103 (found with SQL)
  SELECT enrollment_id
  INTO   v_enr_id
  FROM   enrollments
  WHERE  student_id = 1010
  AND    course_id  = 103;

  pr_record_score(v_enr_id, 87.3, v_msg);
  DBMS_OUTPUT.PUT_LINE('  T8 : 87.3 for 1010 in 103 (enrollment ' || v_enr_id || ') -> ' || v_msg);

  pr_record_score(3, 91.2, v_msg);
  DBMS_OUTPUT.PUT_LINE('  T9 : 91.2 for enrollment 3    -> ' || v_msg);

  pr_record_score(5, 105, v_msg);
  DBMS_OUTPUT.PUT_LINE('  T10: 105  for enrollment 5    -> ' || v_msg);

  pr_record_score(9999, 80, v_msg);
  DBMS_OUTPUT.PUT_LINE('  T11: 80   for enrollment 9999 -> ' || v_msg);

  ------------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('STEP 4 - GPA recalculation (T12, T13)');
  ------------------------------------------------------------------
  pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
  DBMS_OUTPUT.PUT_LINE('  T12: student 1001 GPA ' || TO_CHAR(v_old_gpa, 'FM0.00') ||
                       ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

  pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
  DBMS_OUTPUT.PUT_LINE('  T13: student 1010 GPA ' || TO_CHAR(v_old_gpa, 'FM0.00') ||
                       ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

  ------------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('STEP 5 - Course report for Computer Science');
  ------------------------------------------------------------------
  pr_course_report('Computer Science');

  ------------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('STEP 6 - Verification (T14)');
  ------------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('  Log rows per action for this run:');
  FOR l IN (SELECT action, COUNT(*) AS cnt
            FROM   registrar_log
            WHERE  log_id > v_base_log_id
            GROUP  BY action
            ORDER  BY action)
  LOOP
    DBMS_OUTPUT.PUT_LINE('    ' || RPAD(l.action, 16) || l.cnt);
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('  Functions and procedures of the module:');
  FOR o IN (SELECT object_name, object_type, status
            FROM   user_objects
            WHERE  object_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                                   'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
                                   'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                                   'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                                   'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
            ORDER  BY object_type, object_name)
  LOOP
    DBMS_OUTPUT.PUT_LINE('    ' || RPAD(o.object_type, 11) || RPAD(o.object_name, 26) || o.status);
  END LOOP;

  SELECT COUNT(*)
  INTO   v_invalid
  FROM   user_objects
  WHERE  object_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                         'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
                         'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                         'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                         'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
  AND    status <> 'VALID';
  DBMS_OUTPUT.PUT_LINE('  Objects that are not VALID: ' || v_invalid);

  SELECT COUNT(*) INTO v_count FROM enrollments;
  DBMS_OUTPUT.PUT_LINE('  Enrollments before ROLLBACK: ' || v_count || ' (75 + 1 new)');

  ------------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('STEP 7 - Clean up (ROLLBACK) (T15)');
  ------------------------------------------------------------------
  ROLLBACK;

  SELECT COUNT(*) INTO v_count FROM enrollments;
  DBMS_OUTPUT.PUT_LINE('  Enrollments after ROLLBACK : ' || v_count || ' (expected 75)');

  SELECT COUNT(*) INTO v_count FROM registrar_log WHERE log_id > v_base_log_id;
  DBMS_OUTPUT.PUT_LINE('  Log rows from the test     : ' || v_count || ' (expected 0)');

  SELECT status INTO v_msg FROM students WHERE student_id = 1049;
  DBMS_OUTPUT.PUT_LINE('  Student 1049 status        : ' || v_msg || ' (expected Active)');

  SELECT gpa INTO v_new_gpa FROM students WHERE student_id = 1001;
  DBMS_OUTPUT.PUT_LINE('  Student 1001 GPA           : ' ||
                       TO_CHAR(v_new_gpa, 'FM0.00') || ' (expected 3.80)');
END;
/

-- The same checks written as plain SQL (after the ROLLBACK)
SELECT (SELECT COUNT(*) FROM enrollments)                              AS enrollments_rows,
       (SELECT max_students FROM courses WHERE course_id = 115)        AS course_115_capacity,
       (SELECT status FROM students WHERE student_id = 1049)           AS student_1049_status,
       (SELECT COUNT(*) FROM registrar_log)                            AS log_rows
FROM   dual;
