-- Query: 05_registration_day_test.sql
--This Query will: Registration Day integration test script with rollback`
SET SERVEROUTPUT ON;

BEGIN
    -- Step 1: Test conditions
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    COMMIT; -- temporary commit for setup condition if needed, or keep in txn
END;
/

DECLARE
    v_msg VARCHAR2(200);
    v_old NUMBER;
    v_new NUMBER;
    v_enr_id NUMBER;
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== STEP 2: ENROLLMENT REQUESTS ===');
    
    -- Process 7 requests using cursor loop over dual union all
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
        DBMS_OUTPUT.PUT_LINE(v_msg);
    END LOOP;
    
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 3: SCORES ===');
    
    -- Find enrollment_id for 1010 in 103
    BEGIN
        SELECT enrollment_id INTO v_enr_id FROM enrollments WHERE student_id = 1010 AND course_id = 103 AND ROWNUM = 1;
        pr_record_score(v_enr_id, 87.3, v_msg);
        DBMS_OUTPUT.PUT_LINE(v_msg);
    EXCEPTION WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Enrollment for 1010 in 103 not found.');
    END;
    
    -- Score enrollment 3
    pr_record_score(3, 91.2, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
    
    -- Score 105 for enrollment 5
    pr_record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
    
    -- Score 80 for enrollment 9999
    pr_record_score(9999, 80, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
    
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 4: GPA RECALCULATION ===');
    pr_recalculate_gpa(1001, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('Student 1001 GPA: ' || v_old || ' -> ' || v_new);
    
    pr_recalculate_gpa(1010, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('Student 1010 GPA: ' || v_old || ' -> ' || v_new);
    
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 5: COURSE REPORT (Computer Science) ===');
    pr_course_report('Computer Science');
    
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 6: VERIFICATION LOGS ===');
    FOR log_rec IN (SELECT action, COUNT(*) AS cnt FROM registrar_log GROUP BY action) LOOP
        DBMS_OUTPUT.PUT_LINE(log_rec.action || ': ' || log_rec.cnt);
    END LOOP;
    
    -- Step 7: Clean up (Rollback test transaction)
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 7: ROLLED BACK SUCCESSFULLY ===');
END;
/