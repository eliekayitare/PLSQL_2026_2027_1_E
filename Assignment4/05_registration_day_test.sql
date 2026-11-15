-- ============================================================================
-- SCRIPT  : 05_registration_day_test.sql
-- PURPOSE : Phase 4 - Registration Day Integration Test
-- AUTHOR  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ============================================================================

SET SERVEROUTPUT ON;

DECLARE
    v_msg        VARCHAR2(200);
    v_new_enr_id enrollments.enrollment_id%TYPE;
    v_old_gpa    students.gpa%TYPE;
    v_new_gpa    students.gpa%TYPE;
    v_enr_count  NUMBER;
    v_log_count  NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('================================================================');
    DBMS_OUTPUT.PUT_LINE('AUCA REGISTRAR MODULE - REGISTRATION DAY INTEGRATION TEST');
    DBMS_OUTPUT.PUT_LINE('================================================================');

    -- ------------------------------------------------------------------------
    -- STEP 1: Test Conditions
    -- ------------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('>>> Step 1: Setting test conditions...');
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses  SET max_students = 3    WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('Student 1049 status set to Suspended.');
    DBMS_OUTPUT.PUT_LINE('Course 115 max_students set to 3.');

    -- ------------------------------------------------------------------------
    -- STEP 2: Enrollment Requests (T1 - T7)
    -- ------------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('>>> Step 2: Processing 7 enrollment requests...');
    FOR r IN (
        SELECT 'T1' AS test_id, 1010 AS student_id, 103 AS course_id, 'Enroll 1010 in 103' AS req FROM dual UNION ALL
        SELECT 'T2', 1001, 101, 'Enroll 1001 in 101' FROM dual UNION ALL
        SELECT 'T3', 1016, 110, 'Enroll 1016 in 110' FROM dual UNION ALL
        SELECT 'T4', 1049, 104, 'Enroll 1049 in 104' FROM dual UNION ALL
        SELECT 'T5', 1020, 115, 'Enroll 1020 in 115' FROM dual UNION ALL
        SELECT 'T6', 9999, 101, 'Enroll 9999 in 101' FROM dual UNION ALL
        SELECT 'T7', 1030, 999, 'Enroll 1030 in 999' FROM dual
    ) LOOP
        pr_enroll_student(r.student_id, r.course_id, v_msg);
        DBMS_OUTPUT.PUT_LINE(r.test_id || ' (' || r.req || '): ' || v_msg);
    END LOOP;

    -- ------------------------------------------------------------------------
    -- STEP 3: Scores (T8 - T11)
    -- ------------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('>>> Step 3: Recording scores...');

    -- T8: Score 87.3 for new enrollment of student 1010 in course 103 (query ID)
    SELECT enrollment_id
    INTO v_new_enr_id
    FROM enrollments
    WHERE student_id = 1010 AND course_id = 103;

    pr_record_score(v_new_enr_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('T8  (Score 87.3 for 1010 in 103, ID=' || v_new_enr_id || '): ' || v_msg);

    -- T9: Score 91.2 for enrollment 3
    pr_record_score(3, 91.2, v_msg);
    DBMS_OUTPUT.PUT_LINE('T9  (Score 91.2 for enrollment 3): ' || v_msg);

    -- T10: Score 105 for enrollment 5 (out of range)
    pr_record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('T10 (Score 105 for enrollment 5): ' || v_msg);

    -- T11: Score 80 for enrollment 9999 (non-existent enrollment)
    pr_record_score(9999, 80, v_msg);
    DBMS_OUTPUT.PUT_LINE('T11 (Score 80 for enrollment 9999): ' || v_msg);

    -- ------------------------------------------------------------------------
    -- STEP 4: Recalculate GPA (T12 - T13)
    -- ------------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('>>> Step 4: Recalculating GPAs...');

    -- T12: Recalculate GPA of student 1001
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T12 (Recalculate GPA of 1001): ' || TO_CHAR(v_old_gpa, 'FM990.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM990.00'));

    -- T13: Recalculate GPA of student 1010
    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T13 (Recalculate GPA of 1010): ' || TO_CHAR(v_old_gpa, 'FM990.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM990.00'));

    -- ------------------------------------------------------------------------
    -- STEP 5: Course Report
    -- ------------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('>>> Step 5: Department Report for Computer Science...');
    pr_course_report('Computer Science');

    -- ------------------------------------------------------------------------
    -- STEP 6: Verification (T14)
    -- ------------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('>>> Step 6: Verification...');
    DBMS_OUTPUT.PUT_LINE('T14: REGISTRAR_LOG summary by action:');
    FOR r IN (
        SELECT action, COUNT(*) AS action_count
        FROM registrar_log
        GROUP BY action
        ORDER BY action
    ) LOOP
        DBMS_OUTPUT.PUT_LINE('    ' || RPAD(r.action, 18) || ': ' || r.action_count);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('USER_OBJECTS validity check:');
    FOR r IN (
        SELECT object_type, object_name, status
        FROM user_objects
        WHERE object_name IN (
            'FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
            'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL', 'PR_LOG_ACTION',
            'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE',
            'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT'
        )
        ORDER BY object_type, object_name
    ) LOOP
        DBMS_OUTPUT.PUT_LINE('    ' || RPAD(r.object_type, 10) || ' ' || RPAD(r.object_name, 25) || ': ' || r.status);
    END LOOP;

    -- ------------------------------------------------------------------------
    -- STEP 7: Clean Up (T15)
    -- ------------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('>>> Step 7: Clean up (ROLLBACK)...');
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('ROLLBACK executed successfully.');

    -- Verify enrollments count and log count after rollback
    SELECT COUNT(*) INTO v_enr_count FROM enrollments;
    SELECT COUNT(*) INTO v_log_count FROM registrar_log;
    DBMS_OUTPUT.PUT_LINE('T15 (Post-Rollback Verification):');
    DBMS_OUTPUT.PUT_LINE('    ENROLLMENTS row count : ' || v_enr_count || ' (Expected: 75)');
    DBMS_OUTPUT.PUT_LINE('    REGISTRAR_LOG row count: ' || v_log_count || ' (Expected: 0)');

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('Registration Day Integration Test Completed Successfully.');
END;
/
