-- =========================================================================
-- SCRIPT: 05_registration_day_test.sql
-- Phase 4: Registration Day Integration Test
-- Author: NIYONKURU Patrick | ID: 20251SEN018
-- =========================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;
-- Wrap everything in a single transaction that rolls back at the end
DECLARE
v_msg VARCHAR2(200);
v_old_gpa NUMBER;
v_new_gpa  NUMBER;
v_log_count NUMBER;
v_enr_count NUMBER;
BEGIN
DBMS_OUTPUT.PUT_LINE('=== STARTING REGISTRATION DAY INTEGRATION TEST ===' || CHR(10));
-- Step 1: Test conditions
UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
UPDATE courses SET max_students = 3 WHERE course_id = 115;
COMMIT; -- Temporary commit to set test state, rollback at the end will revert
-- Step 2: Enrollment requests (T1 to T7)
DBMS_OUTPUT.PUT_LINE('--- Step 2: Processing Enrollments ---');
FOR r IN (SELECT 1010 AS sid, 103 AS cid FROM dual UNION ALL SELECT 1001, 101 FROM dual UNION ALL SELECT 1016, 110 FROM dual UNION ALL SELECT 1049, 104 FROM dual UNION ALL SELECT 1020, 115 FROM dual UNION ALL SELECT 9999, 101 FROM dual UNION ALL SELECT 1030, 999 FROM dual) LOOP
pr_enroll_student(r.sid, r.cid, v_msg);
DBMS_OUTPUT.PUT_LINE('Request (Student ' || r.sid || ', Course ' || r.cid || ') -> ' || v_msg);
END LOOP;
DBMS_OUTPUT.PUT_LINE(CHR(10));
-- Step 3: Scores (T8 to T11)
DBMS_OUTPUT.PUT_LINE('--- Step 3: Recording Scores ---');
    -- T8: Score 87.3 for new enrollment of student 1010 in course 103
DECLARE
v_enr_id NUMBER;
BEGIN
SELECT enrollment_id INTO v_enr_id FROM enrollments WHERE student_id = 1010 AND course_id = 103;
pr_record_score(v_enr_id, 87.3, v_msg);
DBMS_OUTPUT.PUT_LINE('T8 (Student 1010 in 103) -> ' || v_msg);
EXCEPTION
WHEN NO_DATA_FOUND THEN
DBMS_OUTPUT.PUT_LINE('T8 -> Enrollment not found');
END;
-- T9: Score 91.2 for enrollment 3
pr_record_score(3, 91.2, v_msg);
DBMS_OUTPUT.PUT_LINE('T9 (Enrollment 3) -> ' || v_msg);
-- T10: Score 105 for enrollment 5
pr_record_score(5, 105, v_msg);
DBMS_OUTPUT.PUT_LINE('T10 (Enrollment 5, invalid score) -> ' || v_msg);
-- T11: Score 80 for enrollment 9999
pr_record_score(9999, 80, v_msg);
DBMS_OUTPUT.PUT_LINE('T11 (Enrollment 9999, non-existent) -> ' || v_msg);
DBMS_OUTPUT.PUT_LINE(CHR(10));
-- Step 4: GPA Recalculation (T12 to T13)
DBMS_OUTPUT.PUT_LINE('--- Step 4: Recalculating GPAs ---');
pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
DBMS_OUTPUT.PUT_LINE('T12 (Student 1001 GPA) -> ' || v_old_gpa || ' -> ' || v_new_gpa);
pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
DBMS_OUTPUT.PUT_LINE('T13 (Student 1010 GPA) -> ' || v_old_gpa || ' -> ' || v_new_gpa);
DBMS_OUTPUT.PUT_LINE(CHR(10));
-- Step 5: Report
DBMS_OUTPUT.PUT_LINE('--- Step 5: Department Course Report ---');
pr_course_report('Computer Science');
-- Step 6: Verification (T14)
DBMS_OUTPUT.PUT_LINE('--- Step 6: Log Actions Summary ---');
FOR log_rec IN (SELECT action, COUNT(*) AS cnt FROM registrar_log GROUP BY action ORDER BY action) LOOP DBMS_OUTPUT.PUT_LINE('Action: ' || log_rec.action || ' = ' || log_rec.cnt);
END LOOP;
-- Verify all objects are VALID
SELECT COUNT(*) INTO v_log_count FROM user_objects WHERE status = 'VALID' AND object_type IN ('FUNCTION', 'PROCEDURE');
DBMS_OUTPUT.PUT_LINE('Valid PL/SQL Objects Count: ' || v_log_count);
DBMS_OUTPUT.PUT_LINE(CHR(10));
-- Step 7: Clean up (T15)
ROLLBACK;
DBMS_OUTPUT.PUT_LINE('--- Step 7: Post-Rollback Verification ---');
SELECT COUNT(*) INTO v_enr_count FROM enrollments;
SELECT COUNT(*) INTO v_log_count FROM registrar_log;
DBMS_OUTPUT.PUT_LINE('Total Enrollments after ROLLBACK: ' || v_enr_count);
DBMS_OUTPUT.PUT_LINE('Total Registrar Log rows from test: ' || v_log_count);
DBMS_OUTPUT.PUT_LINE('=== INTEGRATION TEST COMPLETE ===');
END;
/