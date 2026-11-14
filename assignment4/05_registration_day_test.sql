-- =====================================================
-- 1. PREPARE DATA TEST
-- Purpose : Temporarily modify all records for the integration testing.
-- Rules   : R1, R3, R9
-- =====================================================

DECLARE
    v_message VARCHAR2(200);
    v_new_enrollment_id NUMBER;
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
    v_initial_log_id NUMBER;
    v_total_enrollments NUMBER;
    v_test_logs NUMBER;
BEGIN
SELECT NVL(MAX(log_id), 0)
INTO v_initial_log_id
FROM registrar_log;
-- conditions verifying

    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('Test conditions prepared.');

-- Requests for Enrollment

    FOR r IN (
        SELECT 1010 student_id, 103 course_id FROM dual
        UNION ALL
        SELECT 1001, 101 FROM dual
        UNION ALL
        SELECT 1016, 110 FROM dual
        UNION ALL
        SELECT 1049, 104 FROM dual
        UNION ALL
        SELECT 1020, 115 FROM dual
        UNION ALL
        SELECT 9999, 101 FROM dual
        UNION ALL
        SELECT 1030, 999 FROM dual
    )
    LOOP
        pr_enroll_student(
            r.student_id,
            r.course_id,
            v_message
        );

        DBMS_OUTPUT.PUT_LINE(v_message);
    END LOOP;

 -- score record report

    SELECT enrollment_id
    INTO v_new_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
    AND course_id = 103
    AND status = 'Active';

    pr_record_score(v_new_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    pr_record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

 -- Recalculate GPA

    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE('Student 1001 GPA: ' || v_old_gpa || ' -> ' || v_new_gpa);

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE('Student 1010 GPA: ' ||  v_old_gpa || ' -> ' || v_new_gpa);

 -- The Generate report

    DBMS_OUTPUT.PUT_LINE('Step 5: Computer Science Report');

    pr_course_report('Computer Science');

 -- To verify

    DBMS_OUTPUT.PUT_LINE('Step 6: Log Verification');

    FOR r IN (
        SELECT action, COUNT(*) AS total
        FROM registrar_log
        WHERE log_id > v_initial_log_id
        GROUP BY action
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(r.action || ': ' || r.total);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Checking object validity...');

    FOR r IN (
        SELECT object_name, object_type, status
        FROM user_objects
        WHERE object_type IN ('FUNCTION', 'PROCEDURE')
AND (
    SUBSTR(object_name, 1, 3) = 'FN_'
    OR SUBSTR(object_name, 1, 3) = 'PR_'
)
ORDER BY object_type, object_name
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            r.object_name || ' - ' || r.status
        );
    END LOOP;
    
-- Rollback stage

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('Step 7: Rollback completed.');

    SELECT COUNT(*)
    INTO v_total_enrollments
    FROM enrollments;

    SELECT COUNT(*)
    INTO v_test_logs
    FROM registrar_log
    WHERE log_id > v_initial_log_id;

    DBMS_OUTPUT.PUT_LINE('Total enrollments after rollback: ' || v_total_enrollments);

    DBMS_OUTPUT.PUT_LINE('Test log records after rollback: ' || v_test_logs);
END;
/