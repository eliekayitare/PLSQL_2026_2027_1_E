--------------------------------------------------------------------------------
-- SCRIPT: 05_registration_day_test.sql
-- PURPOSE: Registration Day integration test script fulfilling Phase 4 instructions.
--          Runs all steps in a single transaction and ends with ROLLBACK.
-- AUTHOR: Jean D'Amour Ndagijimana (ID: 20251SEN017)
--------------------------------------------------------------------------------

SET SERVEROUTPUT ON;
SET VERIFY OFF;

DECLARE
v_msg VARCHAR2(200);
v_enroll_id NUMBER;
v_old_gpa NUMBER;
v_new_gpa NUMBER;
v_log_count NUMBER;
v_enroll_count NUMBER;
BEGIN
DBMS_OUTPUT.PUT_LINE('====================================================================');
DBMS_OUTPUT.PUT_LINE('           AUCA REGISTRAR - REGISTRATION DAY INTEGRATION TEST       ');
DBMS_OUTPUT.PUT_LINE('====================================================================');

-- Step 1: Test conditions

UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
UPDATE courses SET max_students = 3 WHERE course_id = 115;
COMMIT;
    
DBMS_OUTPUT.PUT_LINE('(Step 1 Completed) Student 1049 suspended, course 115 max set to 3.');

-- Step 2: Enrollment requests

DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- STEP 2: PROCESSING ENROLLMENT REQUESTS ---');
FOR req IN (
SELECT 1010 AS student_id, 103 AS course_id FROM dual UNION ALL
SELECT 1001, 101 FROM dual UNION ALL
SELECT 1016, 110 FROM dual UNION ALL
SELECT 1049, 104 FROM dual UNION ALL
SELECT 1020, 115 FROM dual UNION ALL
SELECT 9999, 101 FROM dual UNION ALL
SELECT 1030, 999 FROM dual ) LOOP
pr_enroll_student(req.student_id, req.course_id, v_msg);
DBMS_OUTPUT.PUT_LINE('Request (Student ' || req.student_id || ' -> Course ' || req.course_id || ') => ' || v_msg);
END LOOP;

-- Step 3: Scores

DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- STEP 3: RECORDING SCORES ---');
BEGIN
SELECT enrollment_id INTO v_enroll_id
FROM enrollments
WHERE student_id = 1010 AND course_id = 103;
        
pr_record_score(v_enroll_id, 87.3, v_msg);
DBMS_OUTPUT.PUT_LINE('T8 (Student 1010, Course 103): ' || v_msg);
EXCEPTION
WHEN NO_DATA_FOUND THEN
DBMS_OUTPUT.PUT_LINE('T8 Error: Enrollment not found for student 1010 in course 103');
END;

pr_record_score(3, 91.2, v_msg);
DBMS_OUTPUT.PUT_LINE('T9 (Enrollment 3): ' || v_msg);

pr_record_score(5, 105, v_msg);
DBMS_OUTPUT.PUT_LINE('T10 (Enrollment 5): ' || v_msg);

pr_record_score(9999, 80, v_msg);
DBMS_OUTPUT.PUT_LINE('T11 (Enrollment 9999): ' || v_msg);

-- Step 4: GPA

DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- STEP 4: RECALCULATING GPAs ---');
pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
DBMS_OUTPUT.PUT_LINE('T12 (Student 1001 GPA): ' || v_old_gpa || ' -> ' || v_new_gpa);

pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
DBMS_OUTPUT.PUT_LINE('T13 (Student 1010 GPA): ' || v_old_gpa || ' -> ' || v_new_gpa);

-- Step 5: Report

DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- STEP 5: COURSE REPORT (Computer Science) ---');
pr_course_report('Computer Science');

-- Step 6: Verification

DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- STEP 6: VERIFICATION ---');
FOR log_rec IN (SELECT action, COUNT(*) AS cnt FROM registrar_log GROUP BY action ORDER BY action) LOOP
DBMS_OUTPUT.PUT_LINE('Log Action [ ' || log_rec.action || ' ]: ' || log_rec.cnt);
END LOOP;

SELECT COUNT(*) INTO v_log_count
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
AND status = 'INVALID';
    
DBMS_OUTPUT.PUT_LINE('Invalid Database Objects Count: ' || v_log_count);

-- Step 7: Clean up (ROLLBACK)

ROLLBACK;
    
SELECT COUNT(*) INTO v_enroll_count FROM enrollments;
SELECT COUNT(*) INTO v_log_count FROM registrar_log;
    
DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- STEP 7: CLEAN UP (AFTER ROLLBACK) ---');
DBMS_OUTPUT.PUT_LINE('Total Enrollments in table: ' || v_enroll_count);
DBMS_OUTPUT.PUT_LINE('Total Registrar Log rows from test: ' || v_log_count);
DBMS_OUTPUT.PUT_LINE('====================================================================');
END;
/