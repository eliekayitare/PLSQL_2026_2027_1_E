
-- ===========================================
-- ASSIGNMENT 4: PHASE 4
-- REGISTRATION DAY INTEGRATION TEST
-- Names : Ghislaine Isimbi Kabera | ID: 28036
-- ===========================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

-- Step 1: Prepare test conditions
SAVEPOINT registration_test;

UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

-- Step 2: Seven enrollment requests
DECLARE
    v_message VARCHAR2(200);
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== ENROLLMENT TESTS ===');

    FOR r IN (
        SELECT 1 test_id, 1010 student_id, 103 course_id FROM dual
        UNION ALL SELECT 2, 1001, 101 FROM dual
        UNION ALL SELECT 3, 1016, 110 FROM dual
        UNION ALL SELECT 4, 1049, 104 FROM dual
        UNION ALL SELECT 5, 1020, 115 FROM dual
        UNION ALL SELECT 6, 9999, 101 FROM dual
        UNION ALL SELECT 7, 1030, 999 FROM dual
    )
    LOOP
        pr_enroll_student(
            r.student_id,
            r.course_id,
            v_message
        );

        DBMS_OUTPUT.PUT_LINE(
            'T' || r.test_id || ': ' || v_message
        );
    END LOOP;
END;
/

-- Step 3: Score tests
DECLARE
    v_message VARCHAR2(200);
    v_enrollment_id NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== SCORE TESTS ===');

    SELECT MAX(enrollment_id)
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;

    IF v_enrollment_id IS NOT NULL THEN
        pr_record_score(v_enrollment_id, 87.3, v_message);
        DBMS_OUTPUT.PUT_LINE('T8: ' || v_message);
    ELSE
        DBMS_OUTPUT.PUT_LINE('T8: Enrollment not found');
    END IF;

    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE('T9: ' || v_message);

    pr_record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE('T10: ' || v_message);

    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE('T11: ' || v_message);
END;
/

-- Step 4: GPA recalculation
DECLARE
    v_old NUMBER;
    v_new NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== GPA TESTS ===');

    pr_recalculate_gpa(1001, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE(
        'T12: ' || v_old || ' -> ' || v_new
    );

    pr_recalculate_gpa(1010, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE(
        'T13: ' || v_old || ' -> ' || v_new
    );
END;
/

-- Step 5: Course report
BEGIN
    pr_course_report('Computer Science');
END;
/

-- Step 6: Verify log counts
SELECT action, COUNT(*) AS total
FROM registrar_log
GROUP BY action
ORDER BY action;

-- Check object validity
SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;

-- Step 7: Undo all test changes
ROLLBACK TO registration_test;

-- Verify original data restored
SELECT COUNT(*) AS enrollment_count
FROM enrollments;

SELECT COUNT(*) AS log_count
FROM registrar_log;
