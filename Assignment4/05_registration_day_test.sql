SET SERVEROUTPUT ON;

SELECT COUNT(*) AS enrollments_before_test FROM enrollments;

SELECT COUNT(*) AS log_rows_before_test FROM registrar_log;

DECLARE
  v_msg    VARCHAR2(200);
  v_enr_id enrollments.enrollment_id%TYPE;
  v_old    students.gpa%TYPE;
  v_new    students.gpa%TYPE;
BEGIN
  DBMS_OUTPUT.PUT_LINE('===== STEP 1: Test conditions =====');
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
  UPDATE courses  SET max_students = 3     WHERE course_id  = 115;
  DBMS_OUTPUT.PUT_LINE('Student 1049 suspended, course 115 max_students = 3');

  DBMS_OUTPUT.PUT_LINE('===== STEP 2: Enrollment requests =====');
  FOR r IN (SELECT 'T1' AS test_id, 1010 AS student_id, 103 AS course_id FROM dual UNION ALL
            SELECT 'T2', 1001, 101 FROM dual UNION ALL
            SELECT 'T3', 1016, 110 FROM dual UNION ALL
            SELECT 'T4', 1049, 104 FROM dual UNION ALL
            SELECT 'T5', 1020, 115 FROM dual UNION ALL
            SELECT 'T6', 9999, 101 FROM dual UNION ALL
            SELECT 'T7', 1030, 999 FROM dual)
  LOOP
    pr_enroll_student(r.student_id, r.course_id, v_msg);
    DBMS_OUTPUT.PUT_LINE(r.test_id || ': Enroll ' || r.student_id || ' in '
                         || r.course_id || ' -> ' || v_msg);
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('===== STEP 3: Scores =====');
  SELECT enrollment_id
  INTO   v_enr_id
  FROM   enrollments
  WHERE  student_id = 1010
  AND    course_id  = 103;

  pr_record_score(v_enr_id, 87.3, v_msg);
  DBMS_OUTPUT.PUT_LINE('T8 : Score 87.3 for 1010 in 103 -> ' || v_msg);

  pr_record_score(3, 91.2, v_msg);
  DBMS_OUTPUT.PUT_LINE('T9 : Score 91.2 for enrollment 3 -> ' || v_msg);

  pr_record_score(5, 105, v_msg);
  DBMS_OUTPUT.PUT_LINE('T10: Score 105 for enrollment 5 -> ' || v_msg);

  pr_record_score(9999, 80, v_msg);
  DBMS_OUTPUT.PUT_LINE('T11: Score 80 for enrollment 9999 -> ' || v_msg);

  DBMS_OUTPUT.PUT_LINE('===== STEP 4: GPA =====');
  pr_recalculate_gpa(1001, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('T12: GPA of 1001: ' || TO_CHAR(v_old, 'FM0.00')
                       || ' -> ' || TO_CHAR(v_new, 'FM0.00'));

  pr_recalculate_gpa(1010, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('T13: GPA of 1010: ' || TO_CHAR(v_old, 'FM0.00')
                       || ' -> ' || TO_CHAR(v_new, 'FM0.00'));

  DBMS_OUTPUT.PUT_LINE('===== STEP 5: Report =====');
  pr_course_report('Computer Science');
END;
/

SELECT action, COUNT(*) AS rows_logged
FROM   registrar_log
GROUP BY action
ORDER BY action;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
AND    (object_name LIKE 'FN\_%' ESCAPE '\' OR object_name LIKE 'PR\_%' ESCAPE '\')
ORDER BY object_type, object_name;

ROLLBACK;

SELECT COUNT(*) AS enrollments_after_rollback FROM enrollments;

SELECT COUNT(*) AS log_rows_after_rollback FROM registrar_log;

