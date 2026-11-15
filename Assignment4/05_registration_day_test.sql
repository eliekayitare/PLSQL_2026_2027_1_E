-- ======================================================================
-- Script  : 05_registration_day_test.sql   (Phase 4)
-- Purpose : Registration Day integration test. Runs all steps in ONE
--           transaction and ends with ROLLBACK, 
-- Author  : Munyemana Umuhoza Delice Christella | ID: 28208
-- =================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
  c_suspended     CONSTANT students.status%TYPE := 'Suspended';

  v_message       VARCHAR2(200);
  v_start_log_id  registrar_log.log_id%TYPE;     
  v_enroll_before NUMBER;
  v_enroll_after  NUMBER;
  v_log_after     NUMBER;
  v_enrollment_id enrollments.enrollment_id%TYPE;
  v_old_gpa       students.gpa%TYPE;
  v_new_gpa       students.gpa%TYPE;
  v_invalid       NUMBER := 0;
  v_status        students.status%TYPE;
  v_max_students  courses.max_students%TYPE;
BEGIN
  
  SELECT NVL(MAX(log_id), 0) INTO v_start_log_id FROM registrar_log;
  SELECT COUNT(*)            INTO v_enroll_before FROM enrollments;

  DBMS_OUTPUT.PUT_LINE('===== REGISTRATION DAY TEST =====');
  DBMS_OUTPUT.PUT_LINE('Enrollments before the test: ' || v_enroll_before);

  -- ---------------------------------------------------------
  -- Step 1: test conditions
  -- ---------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- Step 1: test conditions ---');

  UPDATE students SET status = c_suspended WHERE student_id = 1049;
  UPDATE courses  SET max_students = 3     WHERE course_id  = 115;

  DBMS_OUTPUT.PUT_LINE('Student 1049 set to Suspended, course 115 limited to 3 seats');

  -- ---------------------------------------------------------------
  -- Step 2: enrollment requests (cursor FOR loop, tests T1 to T7)
  -- ---------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- Step 2: enrollment requests ---');

    FOR r_request IN (
    SELECT req_no, student_id, course_id
    FROM  (SELECT 1 AS req_no, 1010 AS student_id, 103 AS course_id FROM dual UNION ALL
           SELECT 2, 1001, 101 FROM dual UNION ALL
           SELECT 3, 1016, 110 FROM dual UNION ALL
           SELECT 4, 1049, 104 FROM dual UNION ALL
           SELECT 5, 1020, 115 FROM dual UNION ALL
           SELECT 6, 9999, 101 FROM dual UNION ALL
           SELECT 7, 1030, 999 FROM dual)
    ORDER  BY req_no
  ) LOOP
    pr_enroll_student(r_request.student_id, r_request.course_id, v_message);
    DBMS_OUTPUT.PUT_LINE('T' || r_request.req_no
                         || '  Enroll ' || r_request.student_id
                         || ' in ' || r_request.course_id
                         || '  ->  ' || v_message);
  END LOOP;

  -- ---------------------------------------------------------
  -- Step 3: scores (tests T8 to T11)
  -- ---------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- Step 3: scores ---');

  -- enrollment_id of the new enrollment of student 1010 in course 103
  SELECT enrollment_id
  INTO   v_enrollment_id
  FROM   enrollments
  WHERE  student_id = 1010
  AND    course_id  = 103;

  pr_record_score(v_enrollment_id, 87.3, v_message);
  DBMS_OUTPUT.PUT_LINE('T8   Score 87.3 for 1010 in 103  ->  ' || v_message);

  pr_record_score(3, 91.2, v_message);
  DBMS_OUTPUT.PUT_LINE('T9   Score 91.2 for enrollment 3  ->  ' || v_message);

  pr_record_score(5, 105, v_message);
  DBMS_OUTPUT.PUT_LINE('T10  Score 105 for enrollment 5  ->  ' || v_message);

  pr_record_score(9999, 80, v_message);
  DBMS_OUTPUT.PUT_LINE('T11  Score 80 for enrollment 9999  ->  ' || v_message);

  -- ---------------------------------------------------------
  -- Step 4: GPA (tests T12 and T13)
  -- ---------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- Step 4: GPA ---');

  pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
  DBMS_OUTPUT.PUT_LINE('T12  Student 1001: ' || TO_CHAR(v_old_gpa, 'FM990.00')
                       || ' -> ' || TO_CHAR(v_new_gpa, 'FM990.00'));

  pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
  DBMS_OUTPUT.PUT_LINE('T13  Student 1010: ' || TO_CHAR(v_old_gpa, 'FM990.00')
                       || ' -> ' || TO_CHAR(v_new_gpa, 'FM990.00'));

  -- ---------------------------------------------------------
  -- Step 5: report
  -- ---------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- Step 5: report ---');
  pr_course_report('Computer Science');

  -- ---------------------------------------------------------
  -- Step 6: verification (test T14)
  -- ---------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- Step 6: verification ---');
  DBMS_OUTPUT.PUT_LINE('T14  Log rows for this run, per action:');

  FOR r_log IN (
    SELECT action, COUNT(*) AS total
    FROM   registrar_log
    WHERE  log_id > v_start_log_id
    GROUP  BY action
    ORDER  BY action
  ) LOOP
    DBMS_OUTPUT.PUT_LINE('     ' || RPAD(r_log.action, 16) || r_log.total);
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Functions and procedures of the module:');

  FOR r_obj IN (
    SELECT object_type, object_name, status
    FROM   user_objects
    WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
    AND   (object_name LIKE 'FN\_%' ESCAPE '\'
        OR object_name LIKE 'PR\_%' ESCAPE '\')
    ORDER  BY object_type, object_name
  ) LOOP
    DBMS_OUTPUT.PUT_LINE('     ' || RPAD(r_obj.object_type, 10)
                         || RPAD(r_obj.object_name, 28) || r_obj.status);
    IF r_obj.status <> 'VALID' THEN
      v_invalid := v_invalid + 1;
    END IF;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Objects that are not VALID: ' || v_invalid);

  -- ---------------------------------------------------------
  -- Step 7: clean up (test T15)
  -- ---------------------------------------------------------
  ROLLBACK;

  SELECT COUNT(*) INTO v_enroll_after FROM enrollments;

  SELECT COUNT(*)
  INTO   v_log_after
  FROM   registrar_log
  WHERE  log_id > v_start_log_id;

  SELECT status        INTO v_status       FROM students WHERE student_id = 1049;
  SELECT max_students  INTO v_max_students FROM courses  WHERE course_id  = 115;

  DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- Step 7: after ROLLBACK ---');
  DBMS_OUTPUT.PUT_LINE('T15  Enrollments: ' || v_enroll_after
                       || ' (before the test: ' || v_enroll_before || ')');
  DBMS_OUTPUT.PUT_LINE('     Log rows from the test: ' || v_log_after);
  DBMS_OUTPUT.PUT_LINE('     Student 1049 status: ' || v_status
                       || ' | Course 115 max_students: ' || v_max_students);
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;   
    DBMS_OUTPUT.PUT_LINE('Test stopped by an error: ' || SQLERRM);
END;
/
