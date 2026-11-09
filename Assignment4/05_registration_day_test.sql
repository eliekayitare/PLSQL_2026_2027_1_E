-- ============================================================
-- Assignment 4: The AUCA Registrar Module
-- Phase 4: Registration Day Integration Test
-- Author : Hornella Murerwa | ID: 28229
-- Branch : 28229_hornella_murerwa_assignment4
-- Database: XEPDB1, lecturer user
-- Run with: Run Script (F5) in SQL Developer, after 01 to 04.
--
-- The test is a series of six blocks (A to F) that all run in ONE
-- transaction, in the same session, and end with ROLLBACK, so the lab
-- data is untouched afterwards and the script can be run again and
-- again with the same results. No COMMIT and no DDL is used anywhere
-- (DDL would commit the transaction).
--
-- The whole file can be run at once with F5, or one block at a time by
-- highlighting a block and pressing F5. Run the blocks in order A to F
-- and use the same worksheet / connection for all of them.
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED


-- ============================================================
-- Block A: Step 1 (test conditions) and Step 2 (enrollment requests)
-- ============================================================
DECLARE
  v_msg   VARCHAR2(200);
  v_count NUMBER;
BEGIN
  -- Starting point: the log must be empty, so every log row seen later
  -- belongs to this run
  SELECT COUNT(*) INTO v_count FROM enrollments;
  DBMS_OUTPUT.PUT_LINE('Before the run - enrollments: ' || v_count);
  SELECT COUNT(*) INTO v_count FROM registrar_log;
  DBMS_OUTPUT.PUT_LINE('Before the run - log rows   : ' || v_count);

  -- ---------- Step 1: test conditions ----------
  DBMS_OUTPUT.PUT_LINE('===== Step 1: test conditions =====');
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
  UPDATE courses  SET max_students = 3     WHERE course_id  = 115;
  DBMS_OUTPUT.PUT_LINE('Student 1049 set to Suspended, course 115 limited to 3 seats');

  -- ---------- Step 2: the seven enrollment requests (T1 to T7) ----------
  DBMS_OUTPUT.PUT_LINE('===== Step 2: enrollment requests =====');
  FOR r IN (
    SELECT req_no, student_id, course_id
      FROM (
        SELECT 1 AS req_no, 1010 AS student_id, 103 AS course_id FROM dual
        UNION ALL SELECT 2, 1001, 101 FROM dual
        UNION ALL SELECT 3, 1016, 110 FROM dual
        UNION ALL SELECT 4, 1049, 104 FROM dual
        UNION ALL SELECT 5, 1020, 115 FROM dual
        UNION ALL SELECT 6, 9999, 101 FROM dual
        UNION ALL SELECT 7, 1030, 999 FROM dual
      )
     ORDER BY req_no
  ) LOOP
    pr_enroll_student(r.student_id, r.course_id, v_msg);
    DBMS_OUTPUT.PUT_LINE('T' || r.req_no || '  Enroll ' || r.student_id
                         || ' in ' || r.course_id || ' -> ' || v_msg);
  END LOOP;
END;
/


-- ============================================================
-- Block B: Step 3 (scores, T8 to T11)
-- ============================================================
DECLARE
  v_msg    VARCHAR2(200);
  v_enr_id enrollments.enrollment_id%TYPE;
BEGIN
  DBMS_OUTPUT.PUT_LINE('===== Step 3: scores =====');

  -- The id of the new enrollment is found with SQL, not typed in
  SELECT enrollment_id
    INTO v_enr_id
    FROM enrollments
   WHERE student_id = 1010
     AND course_id  = 103;

  pr_record_score(v_enr_id, 87.3, v_msg);
  DBMS_OUTPUT.PUT_LINE('T8   Score 87.3 for 1010 in 103 (enrollment ' || v_enr_id || ') -> ' || v_msg);

  pr_record_score(3, 91.2, v_msg);
  DBMS_OUTPUT.PUT_LINE('T9   Score 91.2 for enrollment 3    -> ' || v_msg);

  pr_record_score(5, 105, v_msg);
  DBMS_OUTPUT.PUT_LINE('T10  Score 105 for enrollment 5     -> ' || v_msg);

  pr_record_score(9999, 80, v_msg);
  DBMS_OUTPUT.PUT_LINE('T11  Score 80 for enrollment 9999   -> ' || v_msg);
END;
/


-- ============================================================
-- Block C: Step 4 (GPA recalculation, T12 and T13)
-- ============================================================
DECLARE
  v_old students.gpa%TYPE;
  v_new students.gpa%TYPE;
BEGIN
  DBMS_OUTPUT.PUT_LINE('===== Step 4: GPA recalculation =====');

  pr_recalculate_gpa(1001, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('T12  GPA of 1001: ' || TO_CHAR(v_old, 'FM0.00')
                       || ' -> ' || TO_CHAR(v_new, 'FM0.00'));

  pr_recalculate_gpa(1010, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('T13  GPA of 1010: ' || TO_CHAR(v_old, 'FM0.00')
                       || ' -> ' || TO_CHAR(v_new, 'FM0.00'));
END;
/


-- ============================================================
-- Block D: Step 5 (Computer Science report)
-- ============================================================
BEGIN
  DBMS_OUTPUT.PUT_LINE('===== Step 5: Computer Science report =====');
  pr_course_report('Computer Science');
END;
/


-- ============================================================
-- Block E: Step 6 (verification with SQL: log rows and object status)
-- ============================================================
DECLARE
  v_invalid NUMBER;
BEGIN
  -- Block A showed 0 log rows before the run, so every row here is from this run
  DBMS_OUTPUT.PUT_LINE('===== Step 6a: log rows per action for this run (T14) =====');
  FOR r IN (
    SELECT action, COUNT(*) AS cnt
      FROM registrar_log
     GROUP BY action
     ORDER BY action
  ) LOOP
    DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.action, 16) || r.cnt);
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('===== Step 6b: functions and procedures in USER_OBJECTS =====');
  FOR r IN (
    SELECT object_type, object_name, status
      FROM user_objects
     WHERE object_type IN ('FUNCTION', 'PROCEDURE')
     ORDER BY object_type, object_name
  ) LOOP
    DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.object_type, 10) || RPAD(r.object_name, 28) || r.status);
  END LOOP;

  SELECT COUNT(*)
    INTO v_invalid
    FROM user_objects
   WHERE object_type IN ('FUNCTION', 'PROCEDURE')
     AND status <> 'VALID';
  DBMS_OUTPUT.PUT_LINE('  Objects that are not VALID: ' || v_invalid);
END;
/


-- ============================================================
-- Block F: Step 7 (clean up: ROLLBACK, then check with SQL)
-- ============================================================
ROLLBACK;

DECLARE
  v_count  NUMBER;
  v_status students.status%TYPE;
  v_max    courses.max_students%TYPE;
BEGIN
  DBMS_OUTPUT.PUT_LINE('===== Step 7: after ROLLBACK (T15) =====');
  SELECT COUNT(*) INTO v_count FROM enrollments;
  DBMS_OUTPUT.PUT_LINE('  Enrollments                    : ' || v_count);

  SELECT COUNT(*) INTO v_count FROM registrar_log;
  DBMS_OUTPUT.PUT_LINE('  Log rows left                  : ' || v_count);

  SELECT status INTO v_status FROM students WHERE student_id = 1049;
  DBMS_OUTPUT.PUT_LINE('  Status of student 1049         : ' || v_status);

  SELECT max_students INTO v_max FROM courses WHERE course_id = 115;
  DBMS_OUTPUT.PUT_LINE('  max_students of course 115     : ' || v_max);
END;
/

-- Final SQL check: enrollments are back to 75 rows and the log is empty
SELECT (SELECT COUNT(*) FROM enrollments)   AS enrollment_rows,
       (SELECT COUNT(*) FROM registrar_log) AS log_rows
FROM dual;
