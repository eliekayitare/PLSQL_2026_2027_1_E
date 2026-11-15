-- ==============================================================================
-- 05_registration_day_test.sql
-- Phase 4: Registration Day Integration Test
-- Author: SEBATWARE Bonny ID: 28321
-- ==============================================================================
SET SERVEROUTPUT ON;

-- ==============================================================================
-- STEPS 1 TO 5: THE TRANSACTION BLOCK
-- ==============================================================================
DECLARE
    v_msg VARCHAR2(200);
    v_enroll_id NUMBER;
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    -- STEP 1: Test Conditions
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses SET max_students = 3 WHERE course_id = 115;

    -- STEP 2: Enrollment Requests (T1 to T7)
    DBMS_OUTPUT.PUT_LINE('--- STEP 2: ENROLLMENTS ---');
    FOR req IN (
        SELECT 1010 AS sid, 103 AS cid FROM dual UNION ALL
        SELECT 1001, 101 FROM dual UNION ALL
        SELECT 1016, 110 FROM dual UNION ALL
        SELECT 1049, 104 FROM dual UNION ALL
        SELECT 1020, 115 FROM dual UNION ALL
        SELECT 9999, 101 FROM dual UNION ALL
        SELECT 1030, 999 FROM dual
    ) LOOP
        pr_enroll_student(req.sid, req.cid, v_msg);
        DBMS_OUTPUT.PUT_LINE('Req (' || req.sid || ', ' || req.cid || '): ' || v_msg);
    END LOOP;

    -- STEP 3: Scores (T8 to T11)
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- STEP 3: SCORES ---');
    
    -- Find the new enrollment ID for student 1010 in course 103 dynamically
    SELECT enrollment_id INTO v_enroll_id 
    FROM enrollments 
    WHERE student_id = 1010 AND course_id = 103;
    
    pr_record_score(v_enroll_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('T8 (1010 in 103): ' || v_msg);
    
    pr_record_score(3, 91.2, v_msg);
    DBMS_OUTPUT.PUT_LINE('T9 (Enrollment 3): ' || v_msg);
    
    pr_record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('T10 (Enrollment 5): ' || v_msg);
    
    pr_record_score(9999, 80, v_msg);
    DBMS_OUTPUT.PUT_LINE('T11 (Enrollment 9999): ' || v_msg);

    -- STEP 4: GPA Recalculation (T12 and T13)
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- STEP 4: GPA ---');
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T12 (Student 1001): ' || TO_CHAR(v_old_gpa, 'FM9.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM9.00'));
    
    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T13 (Student 1010): ' || TO_CHAR(v_old_gpa, 'FM9.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM9.00'));

    -- STEP 5: Report
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- STEP 5: REPORT ---');
    pr_course_report('Computer Science');
END;
/

-- ==============================================================================
-- STEP 6: VERIFICATION (T14)
-- ==============================================================================
PROMPT 
PROMPT
 --- T14: LOG ROWS FOR THIS RUN ---
SELECT action, COUNT(*) as count
FROM REGISTRAR_LOG
GROUP BY action
ORDER BY action;

PROMPT 
PROMPT 
--- OBJECT STATUS CHECK ---
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN (
    'FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT', 'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL', 
    'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA', 
    'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT'
)
ORDER BY object_type, object_name;

-- ==============================================================================
-- STEP 7: CLEAN UP (T15)
-- ==============================================================================
PROMPT 
PROMPT 
--- EXECUTING ROLLBACK ---
ROLLBACK;

PROMPT 
PROMPT 
--- T15: AFTER ROLLBACK VERIFICATION ---
SELECT 
    (SELECT COUNT(*) FROM enrollments) AS total_enrollments,
    (SELECT COUNT(*) FROM REGISTRAR_LOG) AS test_rows_in_log
FROM dual;
