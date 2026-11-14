-- =================================================================================
-- PHASE 4: Registration Day integration test
-- Single transaction, ends with ROLLBACK so it can be re-run with identical results
-- Author : [kayitesi costah] | ID: [20251SEN112]
-- =================================================================================
SET SERVEROUTPUT ON;
DECLARE
  v_start  DATE := SYSDATE;
  v_msg    VARCHAR2(400);
  v_enr_id enrollments.enrollment_id%TYPE;
  v_old    students.gpa%TYPE;
  v_new    students.gpa%TYPE;
  v_count  NUMBER;
  v_t      NUMBER := 0;
BEGIN
  DBMS_OUTPUT.PUT_LINE('=== STEP 1: Test conditions ===');
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
  UPDATE courses  SET max_students = 3    WHERE course_id  = 115;

  DBMS_OUTPUT.PUT_LINE('=== STEP 2: Enrollment requests ===');
  FOR r IN (SELECT 1 AS t, 1010 AS student_id, 103 AS course_id FROM dual UNION ALL
            SELECT 2, 1001, 101 FROM dual UNION ALL
            SELECT 3, 1016, 110 FROM dual UNION ALL
            SELECT 4, 1049, 104 FROM dual UNION ALL
            SELECT 5, 1020, 115 FROM dual UNION ALL
            SELECT 6, 9999, 101 FROM dual UNION ALL
            SELECT 7, 1030, 999 FROM dual
            ORDER BY 1)
  LOOP
    pr_enroll_student(r.student_id, r.course_id, v_msg);
    DBMS_OUTPUT.PUT_LINE('T' || r.t || ' (' || r.student_id || ' in ' || r.course_id || '): ' || v_msg);
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('=== STEP 3: Scores ===');
  SELECT enrollment_id
  INTO   v_enr_id
  FROM   enrollments
  WHERE  student_id = 1010
  AND    course_id  = 103
  AND    status     = 'Active'
  AND    score IS NULL;

  pr_record_score(v_enr_id, 87.3, v_msg);
  DBMS_OUTPUT.PUT_LINE('T8  (1010 in 103, enrollment ' || v_enr_id || '): ' || v_msg);
  pr_record_score(3, 91.2, v_msg);
  DBMS_OUTPUT.PUT_LINE('T9  (enrollment 3): ' || v_msg);
  pr_record_score(5, 105, v_msg);
  DBMS_OUTPUT.PUT_LINE('T10 (enrollment 5): ' || v_msg);
  pr_record_score(9999, 80, v_msg);
  DBMS_OUTPUT.PUT_LINE('T11 (enrollment 9999): ' || v_msg);

  DBMS_OUTPUT.PUT_LINE('=== STEP 4: GPA ===');
  pr_recalculate_gpa(1001, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('T12 GPA 1001: ' || v_old || ' -> ' || v_new);
  pr_recalculate_gpa(1010, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('T13 GPA 1010: ' || v_old || ' -> ' || v_new);

  DBMS_OUTPUT.PUT_LINE('=== STEP 5: Report ===');
  pr_course_report('Computer Science');

  DBMS_OUTPUT.PUT_LINE('=== STEP 6: Verification ===');
  DBMS_OUTPUT.PUT_LINE('T14 Log rows per action for this run:');
  FOR r IN (SELECT action, COUNT(*) AS cnt
            FROM   registrar_log
            WHERE  logged_at >= v_start
            GROUP BY action
            ORDER BY action)
  LOOP
    DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.action, 18) || r.cnt);
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Object status:');
  FOR r IN (SELECT object_name, object_type, status
            FROM   user_objects
            WHERE  object_type IN ('FUNCTION', 'PROCEDURE')
            AND   (object_name LIKE 'FN\_%' ESCAPE '\' OR object_name LIKE 'PR\_%' ESCAPE '\')
            ORDER BY object_type, object_name)
  LOOP
    DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.object_type, 11) || RPAD(r.object_name, 28) || r.status);
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('=== STEP 7: Clean up ===');
  ROLLBACK;

  SELECT COUNT(*) INTO v_count FROM enrollments;
  DBMS_OUTPUT.PUT_LINE('T15 ENROLLMENTS rows after ROLLBACK: ' || v_count || ' (expected 75)');
  SELECT COUNT(*) INTO v_count FROM registrar_log WHERE logged_at >= v_start;
  DBMS_OUTPUT.PUT_LINE('T15 REGISTRAR_LOG rows from this test: ' || v_count || ' (expected 0)');
END;
/