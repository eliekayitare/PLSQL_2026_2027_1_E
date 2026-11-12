
-- ============================================================
-- AUCA REGISTRAR MODULE - ASSIGNMENT 4
-- PHASE 4: REGISTRATION DAY INTEGRATION TEST
-- Student Name: Emerance Himbazwe
-- Student ID: 28769
-- File: 05_registration_day_test.sql
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE

    -- General variables
    v_message VARCHAR2(4000);

    -- Enrollment variables
    v_new_enrollment_id enrollments.enrollment_id%TYPE;

    -- Score verification variables
    v_old_score enrollments.score%TYPE;
    v_new_score enrollments.score%TYPE;

    -- GPA variables
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;

    -- Log verification variables
    v_start_log_id registrar_log.log_id%TYPE;
    v_action_count NUMBER;

    -- Rollback verification variables
    v_enrollment_count NUMBER;
    v_test_log_count NUMBER;

    -- Cursor containing the seven enrollment requests
    CURSOR c_requests IS
        SELECT 1 AS test_no, 1010 AS student_id, 103 AS course_id
        FROM dual
        UNION ALL
        SELECT 2, 1001, 101 FROM dual
        UNION ALL
        SELECT 3, 1016, 110 FROM dual
        UNION ALL
        SELECT 4, 1049, 104 FROM dual
        UNION ALL
        SELECT 5, 1020, 115 FROM dual
        UNION ALL
        SELECT 6, 9999, 101 FROM dual
        UNION ALL
        SELECT 7, 1030, 999 FROM dual;

BEGIN

    DBMS_OUTPUT.PUT_LINE('============================================');
    DBMS_OUTPUT.PUT_LINE('REGISTRATION DAY INTEGRATION TEST');
    DBMS_OUTPUT.PUT_LINE('============================================');

    -- Save the current log ID before starting this test
    SELECT NVL(MAX(log_id), 0)
    INTO v_start_log_id
    FROM registrar_log;


    -- ========================================================
    -- STEP 1: TEST CONDITIONS
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'STEP 1: TEST CONDITIONS');

    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE(
        'Student 1049 status set to Suspended.'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Course 115 max_students set to 3.'
    );


    -- ========================================================
    -- STEP 2: ENROLLMENT REQUESTS
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'STEP 2: ENROLLMENT REQUESTS');

    FOR r IN c_requests LOOP

        pr_enroll_student(
            r.student_id,
            r.course_id,
            v_message
        );

        DBMS_OUTPUT.PUT_LINE(
            'T' || r.test_no || ': Enroll ' ||
            r.student_id || ' in ' ||
            r.course_id || ' | ' || v_message
        );

    END LOOP;


    -- ========================================================
    -- STEP 3: SCORE RECORDING
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'STEP 3: SCORE RECORDING');

    -- Find the new enrollment ID using SQL.
    -- Do not hardcode the enrollment ID.

    SELECT enrollment_id
    INTO v_new_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;

    DBMS_OUTPUT.PUT_LINE(
        'New enrollment ID for student 1010 in course 103: ' ||
        v_new_enrollment_id
    );

    -- T8: Record score for the new enrollment
    pr_record_score(
        v_new_enrollment_id,
        87.3,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(
        'T8: Score 87.3 for student 1010 in course 103 | ' ||
        v_message
    );

    -- T9: Record score for enrollment 3
    pr_record_score(
        3,
        91.2,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(
        'T9: Score 91.2 for enrollment 3 | ' ||
        v_message
    );

    -- Save the original score of enrollment 5
    SELECT score
    INTO v_old_score
    FROM enrollments
    WHERE enrollment_id = 5;

    -- T10: Attempt to record an invalid score
    pr_record_score(
        5,
        105,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(
        'T10: Score 105 for enrollment 5 | ' ||
        v_message
    );

    -- Check whether the original score remained unchanged
    SELECT score
    INTO v_new_score
    FROM enrollments
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE(
        'Enrollment 5 score before: ' || v_old_score ||
        ' | After: ' || v_new_score
    );

    -- T11: Attempt to record a score for a nonexistent enrollment
    pr_record_score(
        9999,
        80,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(
        'T11: Score 80 for enrollment 9999 | ' ||
        v_message
    );


    -- ========================================================
    -- STEP 4: GPA RECALCULATION
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'STEP 4: GPA RECALCULATION');

    -- T12: Recalculate GPA for student 1001
    pr_recalculate_gpa(
        1001,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'T12: Student 1001 GPA: ' ||
        TO_CHAR(v_old_gpa, 'FM990.00') ||
        ' -> ' ||
        TO_CHAR(v_new_gpa, 'FM990.00')
    );

    -- T13: Recalculate GPA for student 1010
    pr_recalculate_gpa(
        1010,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'T13: Student 1010 GPA: ' ||
        TO_CHAR(v_old_gpa, 'FM990.00') ||
        ' -> ' ||
        TO_CHAR(v_new_gpa, 'FM990.00')
    );


    -- ========================================================
    -- STEP 5: COURSE REPORT
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'STEP 5: COURSE REPORT');

    pr_course_report('Computer Science');


    -- ========================================================
    -- STEP 6: VERIFICATION
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'STEP 6: VERIFICATION');

    -- T14: Show the number of log rows per action
    -- generated during this test run.

    DBMS_OUTPUT.PUT_LINE('T14: REGISTRAR LOG SUMMARY');

    FOR r IN (
        SELECT action, COUNT(*) AS total
        FROM registrar_log
        WHERE log_id > v_start_log_id
        GROUP BY action
        ORDER BY action
    )
    LOOP

        DBMS_OUTPUT.PUT_LINE(
            r.action || ': ' || r.total
        );

    END LOOP;

    -- Verify that all Registrar Module objects are VALID

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'REGISTRAR MODULE OBJECT STATUS');

    FOR r IN (
        SELECT object_name, object_type, status
        FROM user_objects
        WHERE object_name IN (
            'FN_CAN_ENROLL',
            'FN_LETTER_GRADE',
            'FN_SEATS_LEFT',
            'FN_STUDENT_AVERAGE',
            'FN_STUDENT_NAME',
            'PR_COURSE_REPORT',
            'PR_ENROLL_STUDENT',
            'PR_LOG_ACTION',
            'PR_RECALCULATE_ALL_GPAS',
            'PR_RECALCULATE_GPA',
            'PR_RECORD_SCORE',
            'PR_ROUND_SCORE'
        )
        AND object_type IN ('FUNCTION', 'PROCEDURE')
        ORDER BY object_type, object_name
    )
    LOOP

        DBMS_OUTPUT.PUT_LINE(
            r.object_name || ' | ' ||
            r.object_type || ' | ' ||
            r.status
        );

    END LOOP;


    -- ========================================================
    -- STEP 7: CLEAN UP
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'STEP 7: CLEAN UP');

    -- Roll back all changes made during this test
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('ROLLBACK completed.');

    -- Verify that ENROLLMENTS has returned to 75 rows
    SELECT COUNT(*)
    INTO v_enrollment_count
    FROM enrollments;

    DBMS_OUTPUT.PUT_LINE(
        'Enrollment rows after rollback: ' ||
        v_enrollment_count
    );

    -- Verify that no log rows from this test remain
    SELECT COUNT(*)
    INTO v_test_log_count
    FROM registrar_log
    WHERE log_id > v_start_log_id;

    DBMS_OUTPUT.PUT_LINE(
        'Log rows from this test after rollback: ' ||
        v_test_log_count
    );

    DBMS_OUTPUT.PUT_LINE('============================================');
    DBMS_OUTPUT.PUT_LINE('REGISTRATION DAY TEST COMPLETED');
    DBMS_OUTPUT.PUT_LINE('============================================');


EXCEPTION

    WHEN OTHERS THEN

        ROLLBACK;

        DBMS_OUTPUT.PUT_LINE(
            'ERROR: ' || SQLERRM
        );

        RAISE;

END;
/
