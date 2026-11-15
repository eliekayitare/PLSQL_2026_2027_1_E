-- ============================================================================
-- Script : 05_registration_day_test.sql
-- Phase  : Phase 4 - Registration Day Integration Test (20 pts)
-- Purpose: End-to-end simulation of Registration Day testing T1 through T15
--          in a single transaction, ending with ROLLBACK and verification.
-- Author : [Muhire Daddy]  ID: [29637]
-- ============================================================================

SET SERVEROUTPUT ON;

DECLARE
    v_message        VARCHAR2(200);
    v_new_enroll_id  enrollments.enrollment_id%TYPE;
    v_old_gpa        students.gpa%TYPE;
    v_new_gpa        students.gpa%TYPE;

    -- Cursor over the 7 Registration Day enrollment requests (Step 2)
    CURSOR c_requests IS
        SELECT 1 AS test_no, 1010 AS student_id, 103 AS course_id FROM dual UNION ALL
        SELECT 2 AS test_no, 1001 AS student_id, 101 AS course_id FROM dual UNION ALL
        SELECT 3 AS test_no, 1016 AS student_id, 110 AS course_id FROM dual UNION ALL
        SELECT 4 AS test_no, 1049 AS student_id, 104 AS course_id FROM dual UNION ALL
        SELECT 5 AS test_no, 1020 AS student_id, 115 AS course_id FROM dual UNION ALL
        SELECT 6 AS test_no, 9999 AS student_id, 101 AS course_id FROM dual UNION ALL
        SELECT 7 AS test_no, 1030 AS student_id, 999 AS course_id FROM dual
        ORDER BY test_no;
BEGIN
    DBMS_OUTPUT.PUT_LINE('================================================================================');
    DBMS_OUTPUT.PUT_LINE('PHASE 4: REGISTRATION DAY INTEGRATION TEST');
    DBMS_OUTPUT.PUT_LINE('================================================================================');

    -- ------------------------------------------------------------------------
    -- Step 1: Test conditions
    -- ------------------------------------------------------------------------
    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    UPDATE courses
    SET max_capacity = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('[Step 1] Test conditions applied (Student 1049 Suspended, Course 115 capacity = 3).');
    DBMS_OUTPUT.PUT_LINE('');

    -- ------------------------------------------------------------------------
    -- Step 2: Enrollment requests (T1 - T7)
    -- ------------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('[Step 2] Processing Enrollment Requests (T1 - T7):');
    FOR r_req IN c_requests LOOP
        pr_enroll_student(
            p_student_id => r_req.student_id,
            p_course_id  => r_req.course_id,
            p_message    => v_message
        );
        DBMS_OUTPUT.PUT_LINE('  T' || r_req.test_no || ' (Student ' || r_req.student_id ||
                             ' -> Course ' || r_req.course_id || '): ' || v_message);
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('');

    -- ------------------------------------------------------------------------
    -- Step 3: Record Scores (T8 - T11)
    -- ------------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('[Step 3] Recording Scores (T8 - T11):');

    -- T8: Find new enrollment_id of student 1010 in course 103 dynamically via SQL
    SELECT enrollment_id
    INTO v_new_enroll_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;

    pr_record_score(v_new_enroll_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE('  T8  (Score 87.3 for 1010 in 103, ID=' || v_new_enroll_id || '): ' || v_message);

    -- T9: Score 91.2 for enrollment 3
    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE('  T9  (Score 91.2 for enrollment 3): ' || v_message);

    -- T10: Score 105 for enrollment 5
    pr_record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE('  T10 (Score 105 for enrollment 5) : ' || v_message);

    -- T11: Score 80 for enrollment 9999
    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE('  T11 (Score 80 for enrollment 9999): ' || v_message);
    DBMS_OUTPUT.PUT_LINE('');

    -- ------------------------------------------------------------------------
    -- Step 4: Recalculate GPAs (T12 - T13)
    -- ------------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('[Step 4] Recalculating GPAs (T12 - T13):');

    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('  T12 (Student 1001 GPA): ' ||
                         TO_CHAR(v_old_gpa, 'FM0.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('  T13 (Student 1010 GPA): ' ||
                         TO_CHAR(v_old_gpa, 'FM0.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));
    DBMS_OUTPUT.PUT_LINE('');

    -- ------------------------------------------------------------------------
    -- Step 5: Department Course Report for Computer Science
    -- ------------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('[Step 5] Computer Science Course Report:');
    pr_course_report('Computer Science');
END;
/

-- ----------------------------------------------------------------------------
-- Step 6: Verification (SQL recap before ROLLBACK - T14)
-- ----------------------------------------------------------------------------
-- 6a. Show number of rows per action in REGISTRAR_LOG for this run
SELECT action, COUNT(*) AS row_count
FROM registrar_log
GROUP BY action
ORDER BY action;

-- 6b. Show that all module functions and procedures are VALID
SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
  AND object_name IN (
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

-- ----------------------------------------------------------------------------
-- Step 7: Clean up (ROLLBACK and verify baseline restoration - T15)
-- ----------------------------------------------------------------------------
ROLLBACK;

SELECT 
    (SELECT COUNT(*) FROM enrollments)   AS enrollments_after_rollback,
    (SELECT COUNT(*) FROM registrar_log) AS log_rows_after_rollback
FROM dual;