
-- ===========================================
-- AUCA REGISTRAR MODULE
-- PHASE 4: REGISTRATION DAY INTEGRATION TEST
-- Author: Mazimpaka Ikirezi Ora Lesly
-- Student ID: 27802
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(4000);
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
    v_start_log_id registrar_log.log_id%TYPE;
BEGIN

    -- STEP 1: TEST CONDITIONS

    SELECT NVL(MAX(log_id), 0)
    INTO v_start_log_id
    FROM registrar_log;

    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('STEP 1: Test conditions prepared');


    -- STEP 2: ENROLLMENT REQUESTS

    DBMS_OUTPUT.PUT_LINE('STEP 2: Enrollment requests');

    FOR request_rec IN (
        SELECT 1010 AS student_id, 103 AS course_id FROM dual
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
            request_rec.student_id,
            request_rec.course_id,
            v_message
        );

        DBMS_OUTPUT.PUT_LINE(v_message);
    END LOOP;


    -- STEP 3: RECORD SCORES

    DBMS_OUTPUT.PUT_LINE('STEP 3: Recording scores');

    SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
    AND course_id = 103
    AND status = 'Active';

    pr_record_score(v_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    pr_record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);


    -- STEP 4: RECALCULATE GPA

    DBMS_OUTPUT.PUT_LINE('STEP 4: GPA recalculation');

    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE(
        'Student 1001: ' || v_old_gpa || ' -> ' || v_new_gpa
    );

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE(
        'Student 1010: ' || v_old_gpa || ' -> ' || v_new_gpa
    );


    -- STEP 5: COURSE REPORT

    DBMS_OUTPUT.PUT_LINE('STEP 5: Computer Science report');

    pr_course_report('Computer Science');


    -- STEP 6: LOG VERIFICATION

    DBMS_OUTPUT.PUT_LINE('STEP 6: Log counts');

    FOR log_rec IN (
        SELECT action, COUNT(*) AS total
        FROM registrar_log
        WHERE log_id > v_start_log_id
        GROUP BY action
        ORDER BY action
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            log_rec.action || ': ' || log_rec.total
        );
    END LOOP;


    -- VERIFY ALL FUNCTIONS AND PROCEDURES

    DBMS_OUTPUT.PUT_LINE('OBJECT STATUS');

    FOR obj_rec IN (
        SELECT object_name, status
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
        ORDER BY object_name
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            obj_rec.object_name || ': ' || obj_rec.status
        );
    END LOOP;


    -- STEP 7: ROLLBACK

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('STEP 7: ROLLBACK completed');

END;
/


-- ===========================================
-- VERIFY ROLLBACK
-- ===========================================

SELECT COUNT(*) AS total_enrollments
FROM enrollments;

SELECT COUNT(*) AS total_test_logs
FROM registrar_log
WHERE logged_at >= TRUNC(SYSDATE)
AND log_id NOT IN (
    SELECT log_id
    FROM registrar_log
);


-- ===========================================
-- END OF PHASE 4
-- ===========================================


SELECT COUNT(*) AS total_logs
FROM registrar_log;

