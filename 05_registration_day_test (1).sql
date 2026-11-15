-- ===========================================================
-- Script  : 05_registration_day_test.sql   (Phase 4)
-- Purpose : simulates Registration Day in ONE transaction and ends
--           with ROLLBACK, so it can be re-run with the same results
-- Author  : Barahira Shimwa Organ | ID: 28993
-- ===========================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

DECLARE
  v_msg        VARCHAR2(400);
  v_enr_id     enrollments.enrollment_id%TYPE;
  v_old_gpa    students.gpa%TYPE;
  v_new_gpa    students.gpa%TYPE;
BEGIN
  DBMS_OUTPUT.PUT_LINE('=== Step 1: test conditions ===');
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
  DBMS_OUTPUT.PUT_LINE('Student 1049 -> Suspended (rows: ' || SQL%ROWCOUNT || ')');
  UPDATE courses SET max_students = 3 WHERE course_id = 115;
  DBMS_OUTPUT.PUT_LINE('Course 115 max_students -> 3 (rows: ' || SQL%ROWCOUNT || ')');

  DBMS_OUTPUT.PUT_LINE('=== Step 2: enrollment requests ===');
  FOR r IN (SELECT 'T1' AS test_id, 1010 AS student_id,  103 AS course_id FROM dual
            UNION ALL SELECT 'T2', 1001, 101 FROM dual
            UNION ALL SELECT 'T3', 1016, 110 FROM dual
            UNION ALL SELECT 'T4', 1049, 104 FROM dual
            UNION ALL SELECT 'T5', 1020, 115 FROM dual
            UNION ALL SELECT 'T6', 9999, 101 FROM dual
            UNION ALL SELECT 'T7', 1030, 999 FROM dual
            ORDER BY 1)
  LOOP
    pr_enroll_student(r.student_id, r.course_id, v_msg);
    DBMS_OUTPUT.PUT_LINE(r.test_id || ' | enroll ' || r.student_id || ' in '
                         || r.course_id || ' -> ' || v_msg);
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('=== Step 3: scores ===');
  SELECT enrollment_id INTO v_enr_id
    FROM enrollments
   WHERE student_id = 1010 AND course_id = 103;      -- found with SQL, not typed

  pr_record_score(v_enr_id, 87.3, v_msg);
  DBMS_OUTPUT.PUT_LINE('T8  | score 87.3 for enrollment ' || v_enr_id || ' (1010 in 103) -> ' || v_msg);
  pr_record_score(3, 91.2, v_msg);
  DBMS_OUTPUT.PUT_LINE('T9  | score 91.2 for enrollment 3 -> ' || v_msg);
  pr_record_score(5, 105, v_msg);
  DBMS_OUTPUT.PUT_LINE('T10 | score 105 for enrollment 5 -> ' || v_msg);
  pr_record_score(9999, 80, v_msg);
  DBMS_OUTPUT.PUT_LINE('T11 | score 80 for enrollment 9999 -> ' || v_msg);

  DBMS_OUTPUT.PUT_LINE('=== Step 4: GPA recalculation ===');
  pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
  DBMS_OUTPUT.PUT_LINE('T12 | student 1001: ' || TO_CHAR(v_old_gpa, 'FM0.00')
                       || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));
  pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
  DBMS_OUTPUT.PUT_LINE('T13 | student 1010: ' || TO_CHAR(v_old_gpa, 'FM0.00')
                       || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

  DBMS_OUTPUT.PUT_LINE('=== Step 5: course report ===');
  pr_course_report('Computer Science');
END;
/

PROMPT === Step 6a: REGISTRAR_LOG rows per action (this run, before ROLLBACK) ===
SELECT action, COUNT(*) AS rows_logged
  FROM registrar_log
 GROUP BY action
 ORDER BY action;

PROMPT === Step 6b: all module objects must be VALID ===
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_type IN ('FUNCTION', 'PROCEDURE')
   AND REGEXP_LIKE(object_name, '^(FN|PR)_')
 ORDER BY object_type, object_name;

PROMPT === Step 7: clean up ===
ROLLBACK;

SELECT COUNT(*) AS enrollments_after_rollback FROM enrollments;
SELECT COUNT(*) AS registrar_log_rows_after_rollback FROM registrar_log;
