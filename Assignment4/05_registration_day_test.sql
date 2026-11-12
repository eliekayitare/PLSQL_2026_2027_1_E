-- ========================================================
-- SCRIPT : 05_registration_day_test.sql
-- PURPOSE: Comprehensive integration test script & verification
-- Params : None
-- Returns: None
-- Rules  : R1, R2, R3, R4, R5, R6, R7
-- Author : Shema Cedric | ID: 29545
-- ========================================================

SET SERVEROUTPUT ON;
SET DEFINE OFF;

DELETE FROM registrar_log;
COMMIT;

DECLARE
    v_msg       VARCHAR2(400);
    v_old       NUMBER;
    v_new       NUMBER;
    v_enroll_id NUMBER;
BEGIN
    -- Step 1: Test conditions
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses SET max_students = 3 WHERE course_id = 115;

    -- Step 2: Enrollment requests
    FOR r IN (
        SELECT 1010 AS s_id, 103 AS c_id FROM dual UNION ALL
        SELECT 1001, 101 FROM dual UNION ALL
        SELECT 1016, 110 FROM dual UNION ALL
        SELECT 1049, 104 FROM dual UNION ALL
        SELECT 1020, 115 FROM dual UNION ALL
        SELECT 9999, 101 FROM dual UNION ALL
        SELECT 1030, 999 FROM dual
    ) LOOP
        pr_enroll_student(r.s_id, r.c_id, v_msg);
        DBMS_OUTPUT.PUT_LINE(v_msg);
    END LOOP;

    -- Step 3: Record scores
    BEGIN
        SELECT enrollment_id INTO v_enroll_id FROM enrollments WHERE student_id = 1010 AND course_id = 103 AND status = 'Active';
        pr_record_score(v_enroll_id, 87.3, v_msg);
        DBMS_OUTPUT.PUT_LINE(v_msg);
    EXCEPTION WHEN NO_DATA_FOUND THEN NULL;
    END;

    pr_record_score(3, 91.2, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    pr_record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    pr_record_score(9999, 80, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    -- Step 4: Recalculate GPA
    pr_recalculate_gpa(1001, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('Recalculate GPA 1001: ' || v_old || ' -> ' || v_new);

    pr_recalculate_gpa(1010, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('Recalculate GPA 1010: ' || v_old || ' -> ' || v_new);

    -- Step 5: Run course report
    pr_course_report('Computer Science');

    -- Step 6: Log verification
    DBMS_OUTPUT.PUT_LINE('=== LOG COUNTS PER ACTION ===');
    FOR r_log IN (SELECT action, COUNT(*) AS cnt FROM registrar_log GROUP BY action) LOOP
        DBMS_OUTPUT.PUT_LINE(r_log.action || ': ' || r_log.cnt);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('=== INVALID OBJECTS CHECK ===');
    FOR r_obj IN (
        SELECT object_name, object_type 
        FROM user_objects 
        WHERE status != 'VALID' 
          AND object_name IN (
             'FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_CAN_ENROLL', 'FN_SEATS_LEFT', 'FN_STUDENT_AVERAGE', 
             'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA', 
             'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT'
          )
    ) LOOP
        DBMS_OUTPUT.PUT_LINE('Invalid: ' || r_obj.object_name || ' (' || r_obj.object_type || ')');
    END LOOP;

    -- Step 7: Clean up & Rollback verification
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('=== AFTER ROLLBACK ===');
    
    DECLARE
        v_enroll_cnt NUMBER;
        v_log_cnt    NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_enroll_cnt FROM enrollments;
        SELECT COUNT(*) INTO v_log_cnt FROM registrar_log;
        DBMS_OUTPUT.PUT_LINE('Enrollments count: ' || v_enroll_cnt);
        DBMS_OUTPUT.PUT_LINE('Log count (expected 0): ' || v_log_cnt);
    END;
END;
/
ROLLBACK;
