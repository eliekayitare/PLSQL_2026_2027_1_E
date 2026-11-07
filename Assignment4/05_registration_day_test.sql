-- Phase 4: Registration Day integration test
-- Author : Nicolas Kavumbagu | ID: 28289

SET SERVEROUTPUT ON

DECLARE
  v_message VARCHAR2(200);
  v_enr_id  enrollments.enrollment_id%TYPE;
  v_old_gpa students.gpa%TYPE;
  v_new_gpa students.gpa%TYPE;
BEGIN
  -- Step 1: test conditions
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
  UPDATE courses  SET max_students = 3     WHERE course_id  = 115;

  -- Step 2: enrollment requests
  FOR r IN (SELECT 1010 AS student_id, 103 AS course_id FROM dual
            UNION ALL SELECT 1001, 101 FROM dual
            UNION ALL SELECT 1016, 110 FROM dual
            UNION ALL SELECT 1049, 104 FROM dual
            UNION ALL SELECT 1020, 115 FROM dual
            UNION ALL SELECT 9999, 101 FROM dual
            UNION ALL SELECT 1030, 999 FROM dual)
  LOOP
    pr_enroll_student(r.student_id, r.course_id, v_message);
    DBMS_OUTPUT.PUT_LINE('Enroll ' || r.student_id || ' in ' || r.course_id || ': ' || v_message);
  END LOOP;

  -- Step 3: scores
  SELECT MAX(enrollment_id)
  INTO   v_enr_id
  FROM   enrollments
  WHERE  student_id = 1010
  AND    course_id  = 103;

  pr_record_score(v_enr_id, 87.3, v_message);
  DBMS_OUTPUT.PUT_LINE('Score 87.3 for 1010 in 103: ' || v_message);
  pr_record_score(3, 91.2, v_message);
  DBMS_OUTPUT.PUT_LINE('Score 91.2 for enrollment 3: ' || v_message);
  pr_record_score(5, 105, v_message);
  DBMS_OUTPUT.PUT_LINE('Score 105 for enrollment 5: ' || v_message);
  pr_record_score(9999, 80, v_message);
  DBMS_OUTPUT.PUT_LINE('Score 80 for enrollment 9999: ' || v_message);

  -- Step 4: GPA
  pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
  DBMS_OUTPUT.PUT_LINE('GPA of 1001: ' || v_old_gpa || ' -> ' || v_new_gpa);
  pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
  DBMS_OUTPUT.PUT_LINE('GPA of 1010: ' || v_old_gpa || ' -> ' || v_new_gpa);

  -- Step 5: report
  pr_course_report('Computer Science');
END;
/

-- Step 6: verification
SELECT action, COUNT(*) AS rows_logged
FROM   registrar_log
GROUP  BY action
ORDER  BY action;

SELECT object_type, object_name, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
AND    object_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                       'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL', 'PR_LOG_ACTION',
                       'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE',
                       'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
ORDER  BY object_type, object_name;

-- Step 7: clean up
ROLLBACK;

SELECT COUNT(*) AS enrollments_rows FROM enrollments;
SELECT COUNT(*) AS registrar_log_rows FROM registrar_log;
