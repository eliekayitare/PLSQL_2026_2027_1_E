-- ============================================================================
-- PHASE 4: Registration Day Integration Test
-- Student: Leon Christian | ID: 26478
-- Assignment 4: The AUCA Registrar Module
-- ============================================================================

SET SERVEROUTPUT ON;

-- ===========================================
-- REGISTRATION DAY SIMULATION
-- Runs all tests in a single transaction and rolls back at the end.
-- Includes safety checks for data integrity and cleanup verification.
-- ===========================================
DECLARE
    v_msg       VARCHAR2(200);
    v_old_gpa   NUMBER;
    v_new_gpa   NUMBER;
    v_enroll_id enrollments.enrollment_id%TYPE;
    v_baseline_enrollments NUMBER;
    v_baseline_log_entries NUMBER;
    
    -- Counters for log verification
    v_log_enroll        NUMBER := 0;
    v_log_enroll_rej    NUMBER := 0;
    v_log_score         NUMBER := 0;
    v_log_score_rej     NUMBER := 0;
    v_log_gpa           NUMBER := 0;
BEGIN
    SELECT COUNT(*) INTO v_baseline_enrollments FROM enrollments;
    SELECT COUNT(*) INTO v_baseline_log_entries FROM registrar_log;

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('AUCA REGISTRAR - REGISTRATION DAY TEST');
    DBMS_OUTPUT.PUT_LINE('========================================');
    
    -- ==========================================
    -- STEP 1: Set up test conditions
    -- ==========================================
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('[Setup] Student 1049 suspended, Course 115 capped at 3 seats.');
    
    -- ==========================================
    -- STEP 2: Process enrollment requests via cursor FOR loop
    -- ==========================================
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- Enrollment Requests ---');
    
    FOR r_req IN (
        SELECT 1010 AS sid, 103 AS cid FROM dual UNION ALL
        SELECT 1001, 101 FROM dual UNION ALL
        SELECT 1016, 110 FROM dual UNION ALL
        SELECT 1049, 104 FROM dual UNION ALL
        SELECT 1020, 115 FROM dual UNION ALL
        SELECT 9999, 101 FROM dual UNION ALL
        SELECT 1030, 999 FROM dual
    ) LOOP
        BEGIN
            pr_enroll_student(r_req.sid, r_req.cid, v_msg);
            DBMS_OUTPUT.PUT_LINE('T' || (r_req.sid - 1009) || ': Enroll ' || r_req.sid || ' in ' || r_req.cid || ' -> ' || v_msg);
        EXCEPTION
            WHEN OTHERS THEN
                DBMS_OUTPUT.PUT_LINE('T' || (r_req.sid - 1009) || ': ERROR - ' || SQLERRM);
        END;
    END LOOP;
    
    -- ==========================================
    -- STEP 3: Record scores
    -- ==========================================
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- Score Recording ---');
    
    -- T8: Find enrollment_id for student 1010 in course 103 dynamically
    BEGIN
        SELECT enrollment_id INTO v_enroll_id 
        FROM enrollments 
        WHERE student_id = 1010 AND course_id = 103;
        
        pr_record_score(v_enroll_id, 87.3, v_msg);
        DBMS_OUTPUT.PUT_LINE('T8: Score 87.3 for enrollment ' || v_enroll_id || ' -> ' || v_msg);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('T8: ERROR - Enrollment not found for 1010/103');
    END;
    
    -- T9: Score for existing enrollment 3
    pr_record_score(3, 91.2, v_msg);
    DBMS_OUTPUT.PUT_LINE('T9: Score 91.2 for enrollment 3 -> ' || v_msg);
    
    -- T10: Invalid score (105) for enrollment 5
    pr_record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('T10: Score 105 for enrollment 5 -> ' || v_msg);
    
    -- T11: Non-existent enrollment 9999
    pr_record_score(9999, 80, v_msg);
    DBMS_OUTPUT.PUT_LINE('T11: Score 80 for enrollment 9999 -> ' || v_msg);
    
    -- ==========================================
    -- STEP 4: Recalculate GPAs
    -- ==========================================
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- GPA Recalculation ---');
    
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T12: GPA 1001: ' || v_old_gpa || ' -> ' || v_new_gpa);
    
    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T13: GPA 1010: ' || v_old_gpa || ' -> ' || v_new_gpa);
    
    -- ==========================================
    -- STEP 5: Course Report
    -- ==========================================
    DBMS_OUTPUT.PUT_LINE('');
    pr_course_report('Computer Science');
    
    -- ==========================================
    -- STEP 6: Verification Queries
    -- ==========================================
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- Log Verification ---');
    
    SELECT COUNT(*) INTO v_log_enroll FROM registrar_log WHERE action = 'ENROLL';
    SELECT COUNT(*) INTO v_log_enroll_rej FROM registrar_log WHERE action = 'ENROLL_REJECTED';
    SELECT COUNT(*) INTO v_log_score FROM registrar_log WHERE action = 'SCORE';
    SELECT COUNT(*) INTO v_log_score_rej FROM registrar_log WHERE action = 'SCORE_REJECTED';
    SELECT COUNT(*) INTO v_log_gpa FROM registrar_log WHERE action = 'GPA_UPDATE';
    
    DBMS_OUTPUT.PUT_LINE('ENROLL: ' || v_log_enroll);
    DBMS_OUTPUT.PUT_LINE('ENROLL_REJECTED: ' || v_log_enroll_rej);
    DBMS_OUTPUT.PUT_LINE('SCORE: ' || v_log_score);
    DBMS_OUTPUT.PUT_LINE('SCORE_REJECTED: ' || v_log_score_rej);
    DBMS_OUTPUT.PUT_LINE('GPA_UPDATE: ' || v_log_gpa);
    
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- Object Status ---');
    FOR obj IN (SELECT object_name, status FROM user_objects 
                WHERE object_type IN ('FUNCTION', 'PROCEDURE') 
                AND (object_name LIKE 'FN_%' OR object_name LIKE 'PR_%')
                ORDER BY object_name) LOOP
        DBMS_OUTPUT.PUT_LINE(obj.object_name || ': ' || obj.status);
    END LOOP;
    
    -- ==========================================
    -- STEP 7: Clean up and verify rollback
    -- ==========================================
    ROLLBACK;
    
    DECLARE
        v_enroll_count NUMBER;
        v_current_log_count NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_enroll_count FROM enrollments;
        SELECT COUNT(*) INTO v_current_log_count FROM registrar_log;
        
        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('--- Post-Rollback Verification ---');
        DBMS_OUTPUT.PUT_LINE('Enrollments count: ' || v_enroll_count || ' (Baseline: ' || v_baseline_enrollments || ')');
        DBMS_OUTPUT.PUT_LINE('Log entries: ' || v_current_log_count || ' (Baseline: ' || v_baseline_log_entries || ')');
        
        IF v_enroll_count = v_baseline_enrollments AND v_current_log_count = v_baseline_log_entries THEN
            DBMS_OUTPUT.PUT_LINE('✅ CLEANUP SUCCESSFUL - Database restored to original state');
        ELSE
            DBMS_OUTPUT.PUT_LINE('❌ CLEANUP FAILED - Manual intervention required');
        END IF;
    END;
    
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('REGISTRATION DAY TEST COMPLETED');
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/