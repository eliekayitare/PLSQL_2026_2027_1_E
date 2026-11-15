
-- =====================================================================
-- SCRIPT: 05_registration_day_test.sql
-- Purpose: Phase 4 Registration Day Integration Test Suite
-- Author : IZERE UMWALI CHRISTA | ID: 28285
-- Description: Executes busy registration day scenario within a 
--              single transaction, verifying all constraints and concluding with ROLLBACK.
-- =====================================================================

SET SERVEROUTPUT ON;
SET DEFINE OFF;

DECLARE
    v_msg        VARCHAR2(200);
    v_old_gpa    NUMBER;
    v_new_gpa    NUMBER;
    v_enr_id     NUMBER;
    v_count      NUMBER;
    v_enr_rows   NUMBER;
    v_log_rows   NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=====================================================');
    DBMS_OUTPUT.PUT_LINE('    AUCA REGISTRAR MODULE - REGISTRATION TEST START   ');
    DBMS_OUTPUT.PUT_LINE('=====================================================');

    -- Step 1: Test conditions
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    COMMIT; -- Save baseline setup before transactional test execution

    -- Step 2: Enrollment requests (T1 to T7)
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- STEP 2: ENROLLMENT REQUESTS (T1 - T7) ---');
    FOR r IN (
        SELECT 1010 AS sid, 103 AS cid FROM dual UNION ALL
        SELECT 1001, 101 FROM dual UNION ALL
        SELECT 1016, 110 FROM dual UNION ALL
        SELECT 1049, 104 FROM dual UNION ALL
        SELECT 1020, 115 FROM dual UNION ALL
        SELECT 9999, 101 FROM dual UNION ALL
        SELECT 1030, 999 FROM dual
    ) LOOP
        pr_enroll_student(r.sid, r.cid, v_msg);
        DBMS_OUTPUT.PUT_LINE('Enroll [Student ' || r.sid || ', Course ' || r.cid || '] -> ' || v_msg);
    END LOOP;

    -- Step 3: Scores (T8 to T11)
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- STEP 3: SCORE RECORDINGS (T8 - T11) ---');
    
    -- T8: Find enrollment_id dynamically for student 1010 in course 103
    BEGIN
        SELECT enrollment_id INTO v_enr_id
        FROM enrollments
        WHERE student_id = 1010 AND course_id = 103 AND score IS NULL;
        
        pr_record_score(v_enr_id, 87.3, v_msg);
        DBMS_OUTPUT.PUT_LINE('T8 (Score 87.3 for 1010 in 103) -> ' || v_msg);
    EXCEPTION WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('T8 -> Active enrollment not found.');
    END;

    -- T9: Score 91.2 for enrollment 3
    pr_record_score(3, 91.2, v_msg);
    DBMS_OUTPUT.PUT_LINE('T9 (Score 91.2 for enrollment 3) -> ' || v_msg);

    -- T10: Score 105 for enrollment 5
    pr_record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('T10 (Score 105 for enrollment 5) -> ' || v_msg);

    -- T11: Score 80 for enrollment 9999
    pr_record_score(9999, 80, v_msg);
    DBMS_OUTPUT.PUT_LINE('T11 (Score 80 for enrollment 9999) -> ' || v_msg);

    -- Step 4: GPA Recalculations (T12 & T13)
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- STEP 4: GPA RECALCULATIONS (T12 - T13) ---');
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T12 (GPA 1001) -> ' || v_old_gpa || ' -> ' || v_new_gpa);

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T13 (GPA 1010) -> ' || v_old_gpa || ' -> ' || v_new_gpa);

    -- Step 5: Department Report
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- STEP 5: COURSE REPORT ---');
    pr_course_report('Computer Science');

    -- Step 6: Verification (T14)
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- STEP 6: VERIFICATION (T14) ---');
    SELECT COUNT(*) INTO v_count FROM user_objects WHERE status != 'VALID';
    DBMS_OUTPUT.PUT_LINE('Invalid Database Objects Count: ' || v_count);

    FOR log_r IN (SELECT action, COUNT(*) AS cnt FROM registrar_log GROUP BY action) LOOP
        DBMS_OUTPUT.PUT_LINE('T14 Log Summary -> Action: ' || RPAD(log_r.action, 16) || ' Count: ' || log_r.cnt);
    END LOOP;

    -- Step 7: Clean up with ROLLBACK (T15)
    ROLLBACK;
    
    SELECT COUNT(*) INTO v_enr_rows FROM enrollments;
    SELECT COUNT(*) INTO v_log_rows FROM registrar_log;
    
    DBMS_OUTPUT.PUT_LINE(CHR(10));
    DBMS_OUTPUT.PUT_LINE('=====================================================');
    DBMS_OUTPUT.PUT_LINE('T15 Verification After ROLLBACK:');
    DBMS_OUTPUT.PUT_LINE('  Enrollments Table Rows: ' || v_enr_rows || ' (Expected: 75)');
    DBMS_OUTPUT.PUT_LINE('  Registrar Log Rows    : ' || v_log_rows);
    DBMS_OUTPUT.PUT_LINE('=====================================================');
END;
/