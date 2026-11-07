-- ============================================================================
-- SCRIPT  : 05_registration_day_test.sql
-- PURPOSE : Registration Day Integration Test (Fulfilling Tests T1 to T15)
-- AUTHOR  : Senga Samuel Beni | ID: 24002
-- RULES   : R1, R2, R3, R4, R5, R6, R7, R8, R9
-- ============================================================================

SET SERVEROUTPUT ON;
SET DEFINE OFF;

DECLARE
    v_msg             VARCHAR2(200);
    v_new_enroll_id   enrollments.enrollment_id%TYPE;
    v_old_gpa         students.gpa%TYPE;
    v_new_gpa         students.gpa%TYPE;
    v_log_summary     VARCHAR2(500) := '';
    v_enroll_cnt      NUMBER;
    v_log_cnt         NUMBER;

    -- Cursor with exact test requests (T1 to T7)
    CURSOR c_requests IS
        SELECT 1010 AS student_id, 103 AS course_id, 'T1' AS test_id FROM dual UNION ALL
        SELECT 1001, 101, 'T2' FROM dual UNION ALL
        SELECT 1016, 110, 'T3' FROM dual UNION ALL
        SELECT 1049, 104, 'T4' FROM dual UNION ALL
        SELECT 1020, 115, 'T5' FROM dual UNION ALL
        SELECT 9999, 101, 'T6' FROM dual UNION ALL
        SELECT 1030, 999, 'T7' FROM dual;
BEGIN
    DBMS_OUTPUT.PUT_LINE('================================================================');
    DBMS_OUTPUT.PUT_LINE('       PHASE 4: REGISTRATION DAY INTEGRATION TEST (T1-T15)      ');
    DBMS_OUTPUT.PUT_LINE('================================================================');

    -- Step 1: Test Conditions
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses SET max_students = 3 WHERE course_id = 115;

    -- Step 2: Enrollment Requests (T1 - T7)
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- ENROLLMENT REQUESTS (T1 - T7) ---');
    FOR req IN c_requests LOOP
        pr_enroll_student(req.student_id, req.course_id, v_msg);
        DBMS_OUTPUT.PUT_LINE(req.test_id || ': ' || v_msg);
    END LOOP;

    -- Step 3: Scores (T8 - T11)
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- RECORD SCORES (T8 - T11) ---');
    
    BEGIN
        SELECT enrollment_id INTO v_new_enroll_id
          FROM enrollments
         WHERE student_id = 1010 AND course_id = 103;
    EXCEPTION WHEN NO_DATA_FOUND THEN v_new_enroll_id := NULL;
    END;

    pr_record_score(v_new_enroll_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('T8: ' || v_msg);

    pr_record_score(3, 91.2, v_msg);
    DBMS_OUTPUT.PUT_LINE('T9: ' || v_msg);

    pr_record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('T10: ' || v_msg);

    pr_record_score(9999, 80, v_msg);
    DBMS_OUTPUT.PUT_LINE('T11: ' || v_msg);

    -- Step 4: GPA Recalculations (T12 - T13)
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- GPA RECALCULATIONS (T12 - T13) ---');
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T12: ' || TRIM(TO_CHAR(v_old_gpa, '0.00')) || ' -> ' || TRIM(TO_CHAR(v_new_gpa, '0.00')));

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T13: ' || TRIM(TO_CHAR(v_old_gpa, '0.00')) || ' -> ' || TRIM(TO_CHAR(v_new_gpa, '0.00')));

    -- Step 6: Log Summary (T14)
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- LOG ROWS FOR THIS RUN (T14) ---');
    FOR r IN (SELECT action, COUNT(*) AS cnt FROM registrar_log GROUP BY action ORDER BY action) LOOP
        v_log_summary := v_log_summary || r.action || ' ' || r.cnt || ', ';
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('T14: ' || RTRIM(v_log_summary, ', '));

    -- Step 7: Rollback & Clean Up (T15)
    ROLLBACK;

    SELECT COUNT(*) INTO v_enroll_cnt FROM enrollments;
    SELECT COUNT(*) INTO v_log_cnt FROM registrar_log;
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- AFTER ROLLBACK (T15) ---');
    DBMS_OUTPUT.PUT_LINE('T15: ' || v_enroll_cnt || ' enrollments, ' || v_log_cnt || ' test rows in the log');

END;
/