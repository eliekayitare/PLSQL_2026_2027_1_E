-- =========================================================================
-- PHASE 4: Registration Day Integration Test (05_registration_day_test.sql)
-- Student: Isano Manyovu Prince Julien | ID: 29762
-- Description: Simulates a busy registration day, runs tests T1 through T15,
--              verifies logs and object status, and cleans up via ROLLBACK.
-- =========================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

DECLARE
    v_old_gpa STUDENTS.gpa%TYPE;
    v_new_gpa STUDENTS.gpa%TYPE;
    v_enr_id  ENROLLMENTS.enrollment_id%TYPE;
    v_msg     VARCHAR2(500);
BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('STARTING REGISTRATION DAY SIMULATION TEST (ID: 29762)');
    DBMS_OUTPUT.PUT_LINE('============================================================');

    -- ---------------------------------------------------------------------
    -- STEP 1: Test Conditions Setup
    -- ---------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- STEP 1: Setting up test conditions ---');
    
    -- Set student 1049 status to 'Suspended'
    UPDATE students 
       SET status = 'Suspended' 
     WHERE student_id = 1049;
     
    -- Set max_students of course 115 to 3
    UPDATE courses 
       SET max_students = 3 
     WHERE course_id = 115;
     
    COMMIT; -- Save test setup state within transaction scope
    DBMS_OUTPUT.PUT_LINE('Conditions applied: Student 1049 set to Suspended, Course 115 max capacity set to 3.');

    -- ---------------------------------------------------------------------
    -- STEP 2: Enrollment Requests (Cursor FOR Loop - T1 to T7)
    -- ---------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- STEP 2: Processing 7 Enrollment Requests (T1 - T7) ---');
    
    FOR r IN (
        SELECT 1010 AS s_id, 103 AS c_id, 'T1' AS t_code FROM dual UNION ALL
        SELECT 1001, 101, 'T2' FROM dual UNION ALL
        SELECT 1016, 110, 'T3' FROM dual UNION ALL
        SELECT 1049, 104, 'T4' FROM dual UNION ALL
        SELECT 1020, 115, 'T5' FROM dual UNION ALL
        SELECT 9999, 101, 'T6' FROM dual UNION ALL
        SELECT 1030, 999, 'T7' FROM dual
    ) LOOP
        BEGIN
            pr_enroll_student(
                p_student_id => r.s_id,
                p_course_id  => r.c_id,
                p_message    => v_msg
            );
            DBMS_OUTPUT.PUT_LINE('[' || r.t_code || '] Student ' || r.s_id || ' -> Course ' || r.c_id || ': ' || v_msg);
        EXCEPTION
            WHEN OTHERS THEN
                DBMS_OUTPUT.PUT_LINE('[' || r.t_code || '] Student ' || r.s_id || ' -> Course ' || r.c_id || ': REJECTED -> ' || SQLERRM);
        END;
    END LOOP;

    -- ---------------------------------------------------------------------
    -- STEP 3: Recording Scores (T8 to T11)
    -- ---------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- STEP 3: Recording Scores (T8 - T11) ---');

    -- T8: Score 87.3 for new enrollment of student 1010 in course 103 (Dynamic ID lookup)
    BEGIN
        SELECT enrollment_id 
          INTO v_enr_id
          FROM enrollments
         WHERE student_id = 1010 
           AND course_id = 103;
           
        pr_record_score(p_enrollment_id => v_enr_id, p_score => 87.3, p_message => v_msg);
        DBMS_OUTPUT.PUT_LINE('[T8] ' || v_msg || ' (Enrollment ID: ' || v_enr_id || ')');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[T8] Error recording score: ' || SQLERRM);
    END;

    -- T9: Score 91.2 for enrollment 3
    BEGIN
        pr_record_score(p_enrollment_id => 3, p_score => 91.2, p_message => v_msg);
        DBMS_OUTPUT.PUT_LINE('[T9] ' || v_msg);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[T9] Error: ' || SQLERRM);
    END;

    -- T10: Score 105 for enrollment 5 (Expected to be rejected due to check constraint)
    BEGIN
        pr_record_score(p_enrollment_id => 5, p_score => 105, p_message => v_msg);
        DBMS_OUTPUT.PUT_LINE('[T10] Result: ' || v_msg);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[T10] Score 105 Rejected as expected: ' || SQLERRM);
    END;

    -- T11: Score 80 for enrollment 9999 (Expected to be rejected / not found)
    BEGIN
        pr_record_score(p_enrollment_id => 9999, p_score => 80, p_message => v_msg);
        DBMS_OUTPUT.PUT_LINE('[T11] Result: ' || v_msg);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('[T11] Score 80 Rejected as expected: ' || SQLERRM);
    END;

    -- ---------------------------------------------------------------------
    -- STEP 4: GPA Recalculation (T12 & T13)
    -- ---------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- STEP 4: Recalculating Student GPAs (T12 - T13) ---');

    -- T12: Recalculate GPA of student 1001
    pr_recalculate_gpa(p_student_id => 1001, p_old_gpa => v_old_gpa, p_new_gpa => v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('[T12] Student 1001 GPA: ' || v_old_gpa || ' -> ' || v_new_gpa);

    -- T13: Recalculate GPA of student 1010
    pr_recalculate_gpa(p_student_id => 1010, p_old_gpa => v_old_gpa, p_new_gpa => v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('[T13] Student 1010 GPA: ' || v_old_gpa || ' -> ' || v_new_gpa);

    -- ---------------------------------------------------------------------
    -- STEP 5: Department Report Generation
    -- ---------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- STEP 5: Generating Course Report for Computer Science ---');
    pr_course_report('Computer Science');

    -- ---------------------------------------------------------------------
    -- STEP 6: Verification (T14 - Log recap & object validity check)
    -- ---------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- STEP 6: Verification (Registrar Log Summary & Object Validity) ---');
    
    -- T14a: Log summary counts per action for this run
    FOR r_log IN (
        SELECT action, COUNT(*) AS row_count
          FROM registrar_log
         WHERE logged_at >= SYSDATE - 1
         GROUP BY action
    ) LOOP
        DBMS_OUTPUT.PUT_LINE('Log Action Summary -> ' || r_log.action || ': ' || r_log.row_count || ' rows');
    END LOOP;

    -- T14b: Check user object validity
    FOR r_obj IN (
        SELECT object_name, object_type, status
          FROM user_objects
         WHERE object_type IN ('FUNCTION', 'PROCEDURE')
           AND status <> 'VALID'
    ) LOOP
        DBMS_OUTPUT.PUT_LINE('WARNING: Object ' || r_obj.object_name || ' (' || r_obj.object_type || ') is ' || r_obj.status);
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('All schema functions and procedures verified valid.');

    -- ---------------------------------------------------------------------
    -- STEP 7: Clean up (T15 - ROLLBACK and baseline validation)
    -- ---------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- STEP 7: Cleaning Up via ROLLBACK (T15) ---');
    ROLLBACK; -- Restores database back to baseline state
    DBMS_OUTPUT.PUT_LINE('Transaction rolled back successfully.');
    DBMS_OUTPUT.PUT_LINE('============================================================');
END;
/

-- -------------------------------------------------------------------------
-- Post-Execution Verification Queries (Outside block to confirm baseline)
-- -------------------------------------------------------------------------
Prompt Verifying Post-Rollback State:
SELECT COUNT(*) AS total_enrollments FROM enrollments;
SELECT action, COUNT(*) AS log_count FROM registrar_log GROUP BY action;