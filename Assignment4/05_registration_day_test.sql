-- ============================================================================
-- SCRIPT  : 05_registration_day_test.sql
-- PURPOSE : Phase 4 Registration Day Integration Test (Steps 1 - 7)
-- AUTHOR  : Senga Samuel Beni | ID: 24002
-- RULES   : Single transaction, ends with ROLLBACK for repeatable execution
-- ============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;
SET DEFINE OFF;

-- SQL*Plus bind variable to track baseline log_id
VARIABLE v_last_log NUMBER;

-- Store max log_id prior to test execution
EXEC :v_last_log := 0;
BEGIN
    SELECT NVL(MAX(log_id), 0) INTO :v_last_log FROM registrar_log;
END;
/

DECLARE
    v_msg            VARCHAR2(200);
    v_enrollment_id  enrollments.enrollment_id%TYPE;
    v_old_gpa        students.gpa%TYPE;
    v_new_gpa        students.gpa%TYPE;
BEGIN
    ----------------------------------------------------------------------------
    -- Step 1: Test conditions
    ----------------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('=== Step 1: Test conditions ===');
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses  SET max_students = 3    WHERE course_id = 115;

    ----------------------------------------------------------------------------
    -- Step 2: Enrollment requests
    ----------------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== Step 2: Enrollment requests ===');
    FOR r IN (
        SELECT 'T1' AS test_no, 1010 AS student_id, 103 AS course_id FROM dual
        UNION ALL SELECT 'T2', 1001, 101 FROM dual
        UNION ALL SELECT 'T3', 1016, 110 FROM dual
        UNION ALL SELECT 'T4', 1049, 104 FROM dual
        UNION ALL SELECT 'T5', 1020, 115 FROM dual
        UNION ALL SELECT 'T6', 9999, 101 FROM dual
        UNION ALL SELECT 'T7', 1030, 999 FROM dual
    ) LOOP
        pr_enroll_student(r.student_id, r.course_id, v_msg);
        DBMS_OUTPUT.PUT_LINE(r.test_no || ': ' || v_msg);
    END LOOP;

    ----------------------------------------------------------------------------
    -- Step 3: Scores
    ----------------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== Step 3: Scores ===');
    
    -- Dynamically find enrollment_id for Student 1010 in Course 103
    SELECT enrollment_id
      INTO v_enrollment_id
      FROM enrollments
     WHERE student_id = 1010
       AND course_id  = 103;

    pr_record_score(v_enrollment_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('T8: ' || v_msg);

    pr_record_score(3, 91.2, v_msg);
    DBMS_OUTPUT.PUT_LINE('T9: ' || v_msg);

    pr_record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('T10: ' || v_msg);

    pr_record_score(9999, 80, v_msg);
    DBMS_OUTPUT.PUT_LINE('T11: ' || v_msg);

    ----------------------------------------------------------------------------
    -- Step 4: GPA
    ----------------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== Step 4: GPA ===');
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T12: GPA of 1001: ' || TO_CHAR(v_old_gpa, 'FM0.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T13: GPA of 1010: ' || TO_CHAR(v_old_gpa, 'FM0.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

    ----------------------------------------------------------------------------
    -- Step 5: Report
    ----------------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== Step 5: Report ===');
    pr_course_report('Computer Science');
END;
/

--------------------------------------------------------------------------------
-- Step 6: Verification (SQL recap for T14)
--------------------------------------------------------------------------------
PROMPT === Step 6: Verification (T14) ===
SELECT action, COUNT(*) AS log_rows
  FROM registrar_log
 WHERE log_id > :v_last_log
 GROUP BY action
 ORDER BY action;

PROMPT Checking object validity status:
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_type IN ('FUNCTION', 'PROCEDURE')
 ORDER BY object_name;

--------------------------------------------------------------------------------
-- Step 7: Clean up (ROLLBACK for T15)
--------------------------------------------------------------------------------
ROLLBACK;

PROMPT === Step 7: Clean up (T15) ===
SELECT (SELECT COUNT(*) FROM enrollments) AS total_enrollments,
       (SELECT COUNT(*) FROM registrar_log WHERE log_id > :v_last_log) AS test_logs
  FROM dual;