
-- ============================================================
-- PHASE 4: REGISTRATION DAY TEST
-- Course: INSY 8311 - Database Development with PL/SQL
-- Student: Isaro Roxane
-- Student ID: 28762
-- ============================================================

SET SERVEROUTPUT ON;

-- ------------------------------------------------------------
-- STEP 1: PREPARE TEST CONDITIONS
-- ------------------------------------------------------------

PROMPT STEP 1: Preparing test conditions...

UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

BEGIN
    DBMS_OUTPUT.PUT_LINE('Test conditions prepared.');
END;
/

-- ------------------------------------------------------------
-- STEP 2: TEST SEVEN ENROLLMENT REQUESTS
-- ------------------------------------------------------------

PROMPT STEP 2: Testing enrollment requests...

DECLARE
    v_message VARCHAR2(400);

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
        ORDER BY 1;
BEGIN
    FOR r IN c_requests LOOP
        DBMS_OUTPUT.PUT_LINE(
            'Request ' || r.request_order ||
            ': Student ' || r.student_id ||
            ', Course ' || r.course_id
        );

        pr_enroll_student(
            r.student_id,
            r.course_id,
            v_message
        );

        DBMS_OUTPUT.PUT_LINE(v_message);
        DBMS_OUTPUT.PUT_LINE('------------------------------');
    END LOOP;
END;
/

-- ------------------------------------------------------------
-- STEP 3: TEST SCORE RECORDING
-- ------------------------------------------------------------

PROMPT STEP 3: Testing score recording...

DECLARE
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_message VARCHAR2(400);
BEGIN
    -- Find the new enrollment for student 1010 in course 103.
    SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103
      AND status = 'Active'
      AND score IS NULL;

    DBMS_OUTPUT.PUT_LINE(
        'New enrollment ID: ' || v_enrollment_id
    );

    -- Test 87.3 for the new enrollment.
    pr_record_score(v_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE('Test 1: ' || v_message);

    -- Test 91.2 for enrollment 3.
    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE('Test 2: ' || v_message);

    -- Test invalid score 105 for enrollment 5.
    pr_record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE('Test 3: ' || v_message);

    -- Test nonexistent enrollment 9999.
    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE('Test 4: ' || v_message);
END;
/

-- ------------------------------------------------------------
-- STEP 4: RECALCULATE GPA FOR TWO STUDENTS
-- ------------------------------------------------------------

PROMPT STEP 4: Recalculating student GPAs...

DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    pr_recalculate_gpa(
        1001,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'Student 1001 - Old GPA: ' || v_old_gpa ||
        ', New GPA: ' || v_new_gpa
    );

    pr_recalculate_gpa(
        1010,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'Student 1010 - Old GPA: ' || v_old_gpa ||
        ', New GPA: ' || v_new_gpa
    );
END;
/

-- ------------------------------------------------------------
-- STEP 5: GENERATE COMPUTER SCIENCE COURSE REPORT
-- ------------------------------------------------------------

PROMPT STEP 5: Computer Science course report...

BEGIN
    pr_course_report('Computer Science');
END;
/

-- ------------------------------------------------------------
-- STEP 6: CHECK LOG ACTIONS AND OBJECT VALIDITY
-- ------------------------------------------------------------

PROMPT STEP 6A: Registrar log action counts...

SELECT action, COUNT(*) AS total_actions
FROM registrar_log
GROUP BY action
ORDER BY action;

PROMPT STEP 6B: Check required objects are VALID...

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN (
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
AND object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;

-- ------------------------------------------------------------
-- STEP 7: ROLLBACK ALL REGISTRATION DAY TEST CHANGES
-- ------------------------------------------------------------

PROMPT STEP 7: Rolling back registration day test...

ROLLBACK;

PROMPT Checking original database state...

-- Expected: 75 enrollments.
SELECT COUNT(*) AS total_enrollments
FROM enrollments;

-- Expected: 0 test logs.
SELECT COUNT(*) AS remaining_test_logs
FROM registrar_log;

-- Expected: student 1049 restored to original status.
SELECT student_id, status
FROM students
WHERE student_id = 1049;

-- Expected: course 115 restored to original capacity.
SELECT course_id, course_code, max_students
FROM courses
WHERE course_id = 115;

PROMPT REGISTRATION DAY TEST COMPLETED.
