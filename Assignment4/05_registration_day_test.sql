SET SERVEROUTPUT ON;

-- Step 1: Prepare the test data.
UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

UPDATE courses
SET max_students = 3
WHERE course_id = 115;


-- Step 2: Test the seven enrollment requests.
DECLARE
    CURSOR c_requests IS
        SELECT 1 AS request_order, 1010 AS student_id, 103 AS course_id FROM dual
        UNION ALL
        SELECT 2, 1001, 101 FROM dual
        UNION ALL
        SELECT 3, 1016, 110 FROM dual
        UNION ALL
        SELECT 4, 1049, 104 FROM dual
        UNION ALL
        SELECT 5, 1020, 115 FROM dual
        UNION ALL
        SELECT 6, 9999, 101 FROM dual
        UNION ALL
        SELECT 7, 1030, 999 FROM dual
        ORDER BY request_order;

    v_message VARCHAR2(200);
BEGIN
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT TESTS');

    FOR r IN c_requests LOOP
        pr_enroll_student(
            r.student_id,
            r.course_id,
            v_message
        );

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || r.student_id || ': ' || v_message
        );
    END LOOP;
END;
/

-- Step 3: Find the new enrollment ID for student 1010.
DECLARE
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_message VARCHAR2(200);
BEGIN
    SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;

    DBMS_OUTPUT.PUT_LINE(
        'New enrollment ID: ' || v_enrollment_id
    );

    -- Record the four required scores.
    pr_record_score(v_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    pr_record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

-- Step 4: Recalculate GPA for students 1001 and 1010.
DECLARE
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE(
        'Student 1001 GPA: ' || v_old_gpa || ' -> ' || v_new_gpa
    );

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE(
        'Student 1010 GPA: ' || v_old_gpa || ' -> ' || v_new_gpa
    );
END;
/

-- Step 5: Generate the Computer Science course report.
BEGIN
    pr_course_report('Computer Science');
END;
/

-- Step 6A: Display log counts by action.
SELECT action, COUNT(*) AS total_actions
FROM registrar_log
GROUP BY action
ORDER BY action;

-- Step 6B: Check that all functions and procedures are VALID.
SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
AND object_name IN (
    'FN_LETTER_GRADE',
    'FN_STUDENT_NAME',
    'FN_SEATS_LEFT',
    'FN_STUDENT_AVERAGE',
    'FN_CAN_ENROLL',
    'PR_LOG_ACTION',
    'PR_ROUND_SCORE',
    'PR_ENROLL_STUDENT',
    'PR_RECORD_SCORE',
    'PR_RECALCULATE_GPA',
    'PR_RECALCULATE_ALL_GPAS',
    'PR_COURSE_REPORT'
)
ORDER BY object_type, object_name;

-- Step 7: Roll back all registration day test changes.
ROLLBACK;

-- Verify that the original 75 enrollment rows are restored.
SELECT COUNT(*) AS enrollment_rows_after_rollback
FROM enrollments;

-- Verify that the test log entries have been rolled back.
SELECT COUNT(*) AS log_rows_after_rollback
FROM registrar_log;

