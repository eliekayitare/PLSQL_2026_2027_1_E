-- ============================================================
-- Assignment 4: The AUCA Registrar Module
-- Script  : 05_registration_day_test.sql   (Phase 4)
-- Course  : INSY 8311 - Database Development with PL/SQL
-- Author  : Samuella | ID: 28288

-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

DECLARE
  v_last_log_id     registrar_log.log_id%TYPE;     
  v_enroll_before   NUMBER;
  v_enroll_after    NUMBER;
  v_log_rows_after  NUMBER;
  v_invalid_objects NUMBER;

  v_status_before   students.status%TYPE;
  v_status_after    students.status%TYPE;
  v_max_before      courses.max_students%TYPE;
  v_max_after       courses.max_students%TYPE;

  v_message         VARCHAR2(200);
  v_enrollment_id   enrollments.enrollment_id%TYPE;
  v_old_gpa         students.gpa%TYPE;
  v_new_gpa         students.gpa%TYPE;
BEGIN
  -- Baselines taken before anything changes
  SELECT NVL(MAX(log_id), 0) INTO v_last_log_id   FROM registrar_log;
  SELECT COUNT(*)            INTO v_enroll_before FROM enrollments;
  SELECT status              INTO v_status_before FROM students WHERE student_id = 1049;
  SELECT max_students        INTO v_max_before    FROM courses  WHERE course_id  = 115;

  DBMS_OUTPUT.PUT_LINE('=== REGISTRATION DAY TEST ===');
  DBMS_OUTPUT.PUT_LINE('Enrollments before the test: ' || v_enroll_before);
  DBMS_OUTPUT.PUT_LINE(' ');

  ------------------------------------------------------------
  -- Step 1: Test conditions
  ------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('--- Step 1: test conditions ---');
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
  UPDATE courses  SET max_students = 3     WHERE course_id  = 115;
  DBMS_OUTPUT.PUT_LINE('Student 1049 set to Suspended; course 115 max_students set to 3');
  DBMS_OUTPUT.PUT_LINE(' ');

  ------------------------------------------------------------
  -- Step 2: Enrollment requests meaning the cursor FOR loop over a query
  ------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('--- Step 2: enrollment requests ---');
  FOR r IN (SELECT req_no, test_id, student_id, course_id
            FROM  (SELECT 1 AS req_no, 'T1' AS test_id, 1010 AS student_id, 103 AS course_id FROM dual
                   UNION ALL SELECT 2, 'T2', 1001, 101 FROM dual
                   UNION ALL SELECT 3, 'T3', 1016, 110 FROM dual
                   UNION ALL SELECT 4, 'T4', 1049, 104 FROM dual
                   UNION ALL SELECT 5, 'T5', 1020, 115 FROM dual
                   UNION ALL SELECT 6, 'T6', 9999, 101 FROM dual
                   UNION ALL SELECT 7, 'T7', 1030, 999 FROM dual)
            ORDER BY req_no)
  LOOP
    pr_enroll_student(r.student_id, r.course_id, v_message);
    DBMS_OUTPUT.PUT_LINE(r.test_id || '  Enroll ' || r.student_id || ' in ' || r.course_id
                         || '  ->  ' || v_message);
  END LOOP;
  DBMS_OUTPUT.PUT_LINE(' ');

  ------------------------------------------------------------
  -- Step 3: Scores
  ------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('--- Step 3: scores ---');

  -- the enrollment ID of the new enrollment is found with SQL not typed
  SELECT enrollment_id
  INTO   v_enrollment_id
  FROM   enrollments
  WHERE  student_id = 1010
  AND    course_id  = 103;

  pr_record_score(v_enrollment_id, 87.3, v_message);
  DBMS_OUTPUT.PUT_LINE('T8   Score 87.3 for 1010 in 103 (enrollment ' || v_enrollment_id
                       || ')  ->  ' || v_message);

  pr_record_score(3, 91.2, v_message);
  DBMS_OUTPUT.PUT_LINE('T9   Score 91.2 for enrollment 3  ->  ' || v_message);

  pr_record_score(5, 105, v_message);
  DBMS_OUTPUT.PUT_LINE('T10  Score 105 for enrollment 5  ->  ' || v_message);

  pr_record_score(9999, 80, v_message);
  DBMS_OUTPUT.PUT_LINE('T11  Score 80 for enrollment 9999  ->  ' || v_message);
  DBMS_OUTPUT.PUT_LINE(' ');

  ------------------------------------------------------------
  -- Step 4: GPA
  ------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('--- Step 4: GPA ---');

  pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
  DBMS_OUTPUT.PUT_LINE('T12  GPA of 1001: ' || TO_CHAR(v_old_gpa, 'FM0.00')
                       || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

  pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
  DBMS_OUTPUT.PUT_LINE('T13  GPA of 1010: ' || TO_CHAR(v_old_gpa, 'FM0.00')
                       || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));
  DBMS_OUTPUT.PUT_LINE(' ');

  ------------------------------------------------------------
  -- Step 5: Report
  ------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('--- Step 5: report ---');
  pr_course_report('Computer Science');
  DBMS_OUTPUT.PUT_LINE(' ');

  ------------------------------------------------------------
  -- Step 6: Verification 
  ------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('--- Step 6: verification ---');
  DBMS_OUTPUT.PUT_LINE('T14  REGISTRAR_LOG rows per action for this run:');
  FOR r IN (SELECT action, COUNT(*) AS row_count
            FROM   registrar_log
            WHERE  log_id > v_last_log_id
            GROUP  BY action
            ORDER  BY action)
  LOOP
    DBMS_OUTPUT.PUT_LINE('     ' || RPAD(r.action, 18) || r.row_count);
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('USER_OBJECTS status of the functions and procedures:');
  FOR r IN (SELECT object_type, object_name, status
            FROM   user_objects
            WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
            ORDER  BY object_type, object_name)
  LOOP
    DBMS_OUTPUT.PUT_LINE('     ' || RPAD(r.object_type, 11) || RPAD(r.object_name, 26) || r.status);
  END LOOP;

  SELECT COUNT(*)
  INTO   v_invalid_objects
  FROM   user_objects
  WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
  AND    status <> 'VALID';
  DBMS_OUTPUT.PUT_LINE('     Objects that are not VALID: ' || v_invalid_objects);
  DBMS_OUTPUT.PUT_LINE(' ');

  ------------------------------------------------------------
  -- Step 7: Clean up
  ------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('--- Step 7: clean up ---');
  ROLLBACK;

  SELECT COUNT(*)     INTO v_enroll_after    FROM enrollments;
  SELECT COUNT(*)     INTO v_log_rows_after  FROM registrar_log WHERE log_id > v_last_log_id;
  SELECT status       INTO v_status_after    FROM students WHERE student_id = 1049;
  SELECT max_students INTO v_max_after       FROM courses  WHERE course_id  = 115;

  DBMS_OUTPUT.PUT_LINE('T15  Enrollments: before = ' || v_enroll_before
                       || ', after ROLLBACK = ' || v_enroll_after);
  DBMS_OUTPUT.PUT_LINE('     Log rows from this test after ROLLBACK: ' || v_log_rows_after);
  DBMS_OUTPUT.PUT_LINE('     Student 1049 status: ' || v_status_before || ' -> ' || v_status_after);
  DBMS_OUTPUT.PUT_LINE('     Course 115 max_students: ' || v_max_before || ' -> ' || v_max_after);
END;
/

SELECT COUNT(*) AS enrollments_after_rollback FROM enrollments;
SELECT COUNT(*) AS rows_in_registrar_log      FROM registrar_log;
