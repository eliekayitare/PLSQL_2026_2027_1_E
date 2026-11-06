-- ============================================================
-- PHASE 4: Registration Day integration test
-- One transaction, ends with ROLLBACK (can be run again and again)
-- ============================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

VARIABLE v_last_log NUMBER

DECLARE
    v_msg           VARCHAR2(200);
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_old_gpa       students.gpa%TYPE;
    v_new_gpa       students.gpa%TYPE;
BEGIN
    -- remember the last log_id so that only this run's rows are counted later
    SELECT NVL(MAX(log_id), 0) INTO :v_last_log FROM registrar_log;

    -- Step 1: Test conditions
    DBMS_OUTPUT.PUT_LINE('=== Step 1: Test conditions ===');
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses  SET max_students = 3     WHERE course_id = 115;

    -- Step 2: Enrollment requests
    DBMS_OUTPUT.PUT_LINE('=== Step 2: Enrollment requests ===');
    FOR r IN (SELECT 'T1' AS test_no, 1010 AS student_id, 103 AS course_id FROM dual
              UNION ALL SELECT 'T2', 1001, 101 FROM dual
              UNION ALL SELECT 'T3', 1016, 110 FROM dual
              UNION ALL SELECT 'T4', 1049, 104 FROM dual
              UNION ALL SELECT 'T5', 1020, 115 FROM dual
              UNION ALL SELECT 'T6', 9999, 101 FROM dual
              UNION ALL SELECT 'T7', 1030, 999 FROM dual)
    LOOP
        pr_enroll_student(r.student_id, r.course_id, v_msg);
        DBMS_OUTPUT.PUT_LINE(r.test_no || ': ' || v_msg);
    END LOOP;

    -- Step 3: Scores
    DBMS_OUTPUT.PUT_LINE('=== Step 3: Scores ===');
    SELECT enrollment_id
    INTO   v_enrollment_id
    FROM   enrollments
    WHERE  student_id = 1010
    AND    course_id = 103;

    pr_record_score(v_enrollment_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('T8 : ' || v_msg);

    pr_record_score(3, 91.2, v_msg);
    DBMS_OUTPUT.PUT_LINE('T9 : ' || v_msg);

    pr_record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('T10: ' || v_msg);

    pr_record_score(9999, 80, v_msg);
    DBMS_OUTPUT.PUT_LINE('T11: ' || v_msg);

    -- Step 4: GPA
    DBMS_OUTPUT.PUT_LINE('=== Step 4: GPA ===');
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T12: GPA of 1001: ' || TO_CHAR(v_old_gpa, 'FM0.00')
                         || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T13: GPA of 1010: ' || TO_CHAR(v_old_gpa, 'FM0.00')
                         || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

    -- Step 5: Report
    DBMS_OUTPUT.PUT_LINE('=== Step 5: Report ===');
    pr_course_report('Computer Science');
END;
/

-- Step 6: Verification (T14)
SELECT action, COUNT(*) AS log_rows
FROM   registrar_log
WHERE  log_id > :v_last_log
GROUP  BY action
ORDER  BY action;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                       'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
                       'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                       'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                       'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
ORDER  BY object_type, object_name;

-- Step 7: Clean up (T15)
ROLLBACK;

SELECT COUNT(*) AS enrollments_rows FROM enrollments;

SELECT COUNT(*) AS test_rows_in_log
FROM   registrar_log
WHERE  log_id > :v_last_log;
