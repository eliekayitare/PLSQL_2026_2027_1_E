-- ===========================================
-- PHASE 4: REGISTRATION DAY INTEGRATION TEST
-- Student : Umuhoza Chanisse
-- ID      : 27769
-- ===========================================





-- ============================================================
-- SCRIPT: 05_registration_day_test.sql
-- Purpose : Simulates a complete registration day and tests
--           enrollment requests, score recording, GPA updates,
--           course reporting, logging, and transaction rollback.
-- Params  : None (anonymous PL/SQL block)
-- Returns : Printed test results and SQL verification outputs.
-- Rules   : R1-R9
--           R1: Only Active students can enroll.
--           R2: Prevent duplicate course enrollment.
--           R3: Enforce course capacity.
--           R4: Check GPA for 500-level courses.
--           R5: Validate and round scores.
--           R6: Assign letter grades.
--           R7: Recalculate student GPA.
--           R8: Log registrar actions.
--           R9: Use ROLLBACK to restore test data.
-- Author  : Umuhoza Chanisse | ID: 27769
-- ============================================================


SET SERVEROUTPUT ON;
SET LINESIZE 150;
SET PAGESIZE 100;

-- Store the last existing log ID before the test.
-- This lets us identify only log rows created by this run.
VARIABLE v_start_log_id NUMBER;

BEGIN
    SELECT NVL(MAX(log_id), 0)
    INTO :v_start_log_id
    FROM registrar_log;
END;
/

PROMPT
PROMPT ============================================
PROMPT REGISTRATION DAY INTEGRATION TEST
PROMPT ============================================

DECLARE
    v_message       VARCHAR2(200);
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_old_gpa       students.gpa%TYPE;
    v_new_gpa       students.gpa%TYPE;

BEGIN
    -- ========================================================
    -- STEP 1: TEST CONDITIONS
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE('STEP 1: TEST CONDITIONS');
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------');

    -- Original assignment ID 1049 = current ID 1067 (Willow)
    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1067;

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('Student 1067 set to Suspended.');
    DBMS_OUTPUT.PUT_LINE('Course 115 maximum capacity set to 3.');

    -- ========================================================
    -- STEP 2: ENROLLMENT REQUESTS
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'STEP 2: ENROLLMENT REQUESTS');
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------');

    -- Current IDs correspond to the original assignment students.
    FOR rec IN (
        SELECT 1028 AS student_id, 103 AS course_id FROM dual
        UNION ALL
        SELECT 1019, 101 FROM dual
        UNION ALL
        SELECT 1034, 110 FROM dual
        UNION ALL
        SELECT 1067, 104 FROM dual
        UNION ALL
        SELECT 1038, 115 FROM dual
        UNION ALL
        SELECT 9999, 101 FROM dual
        UNION ALL
        SELECT 1048, 999 FROM dual
    )
    LOOP
        pr_enroll_student(
            rec.student_id,
            rec.course_id,
            v_message
        );

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || rec.student_id ||
            ' / Course ' || rec.course_id ||
            ' : ' || v_message
        );
    END LOOP;

    -- ========================================================
    -- STEP 3: SCORE RECORDING
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'STEP 3: SCORE RECORDING');
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------');

    -- Find the new enrollment ID for Jack (current ID 1028)
    -- in Course 103. Do not hardcode the enrollment ID.
    SELECT MAX(enrollment_id)
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1028
      AND course_id = 103
      AND status = 'Active';

    IF v_enrollment_id IS NOT NULL THEN

        DBMS_OUTPUT.PUT_LINE(
            'New enrollment ID for student 1028: ' ||
            v_enrollment_id
        );

        -- T8: Record score 87.3
        pr_record_score(v_enrollment_id, 87.3, v_message);
        DBMS_OUTPUT.PUT_LINE('T8: ' || v_message);

    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'T8: No new enrollment found for student 1028.'
        );
    END IF;

    -- T9: Record score 91.2 for enrollment 3
    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE('T9: ' || v_message);

    -- T10: Attempt invalid score 105 for enrollment 5
    pr_record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE('T10: ' || v_message);

    -- T11: Attempt score for nonexistent enrollment 9999
    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE('T11: ' || v_message);

    -- ========================================================
    -- STEP 4: GPA RECALCULATION
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'STEP 4: GPA RECALCULATION');
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------');

    -- T12: Original ID 1001 = current ID 1019 (Alice)
    pr_recalculate_gpa(1019, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE(
        'T12 - Alice Johnson: ' ||
        TO_CHAR(v_old_gpa, '0.00') || ' -> ' ||
        TO_CHAR(v_new_gpa, '0.00')
    );

    -- T13: Original ID 1010 = current ID 1028 (Jack)
    pr_recalculate_gpa(1028, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE(
        'T13 - Jack Anderson: ' ||
        TO_CHAR(v_old_gpa, '0.00') || ' -> ' ||
        TO_CHAR(v_new_gpa, '0.00')
    );

    -- ========================================================
    -- STEP 5: COURSE REPORT
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'STEP 5: COMPUTER SCIENCE COURSE REPORT');
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------');

    pr_course_report('Computer Science');

EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE(
            'TEST BLOCK ERROR: ' || SQLERRM
        );
END;
/

-- ============================================================
-- STEP 6: VERIFICATION
-- ============================================================

PROMPT
PROMPT ============================================
PROMPT STEP 6: VERIFICATION
PROMPT ============================================

PROMPT LOG COUNTS FOR THIS TEST RUN:

SELECT action, COUNT(*) AS total
FROM registrar_log
WHERE log_id > :v_start_log_id
GROUP BY action
ORDER BY action;

PROMPT FUNCTION AND PROCEDURE STATUS:

SELECT object_type, object_name, status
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

-- ============================================================
-- STEP 7: CLEANUP
-- ============================================================

PROMPT
PROMPT ============================================
PROMPT STEP 7: CLEANUP AND ROLLBACK
PROMPT ============================================

ROLLBACK;

PROMPT ENROLLMENT COUNT AFTER ROLLBACK:

SELECT COUNT(*) AS total_enrollments
FROM enrollments;

PROMPT TEST LOG ROWS REMAINING AFTER ROLLBACK:

SELECT COUNT(*) AS remaining_test_log_rows
FROM registrar_log
WHERE log_id > :v_start_log_id;
 