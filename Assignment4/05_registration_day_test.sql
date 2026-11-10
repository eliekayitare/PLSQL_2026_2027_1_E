SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(400);

    v_new_enrollment_id enrollments.enrollment_id%TYPE;

    v_old_gpa NUMBER;
    v_new_gpa NUMBER;

    v_start_log_id NUMBER;

    v_enrollment_count NUMBER;
    v_test_log_count NUMBER;

BEGIN

    DBMS_OUTPUT.PUT_LINE('==========================================');
    DBMS_OUTPUT.PUT_LINE('       REGISTRATION DAY TEST START');
    DBMS_OUTPUT.PUT_LINE('==========================================');


    DBMS_OUTPUT.PUT_LINE('STEP 1: Setting test conditions');

    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    DBMS_OUTPUT.PUT_LINE(
        'Student 1049 status changed to Suspended.'
    );

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE(
        'Course 115 maximum capacity changed to 3.'
    );

    SELECT NVL(MAX(log_id), 0)
    INTO v_start_log_id
    FROM registrar_log;


    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('STEP 2: Processing enrollment requests');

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
            p_student_id => request_rec.student_id,
            p_course_id  => request_rec.course_id,
            p_message    => v_message
        );

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || request_rec.student_id ||
            ' | Course ' || request_rec.course_id ||
            ' | Result: ' || v_message
        );

    END LOOP;


    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('STEP 3: Recording scores');

    SELECT enrollment_id
    INTO v_new_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103
      AND status = 'Active';

    DBMS_OUTPUT.PUT_LINE(
        'New enrollment ID for student 1010 in course 103: ' ||
        v_new_enrollment_id
    );

    pr_record_score(
        p_enrollment_id => v_new_enrollment_id,
        p_score         => 87.3,
        p_message       => v_message
    );

    DBMS_OUTPUT.PUT_LINE('T8: ' || v_message);

    pr_record_score(
        p_enrollment_id => 3,
        p_score         => 91.2,
        p_message       => v_message
    );

    DBMS_OUTPUT.PUT_LINE('T9: ' || v_message);
    pr_record_score(
        p_enrollment_id => 5,
        p_score         => 105,
        p_message       => v_message
    );

    DBMS_OUTPUT.PUT_LINE('T10: ' || v_message);

    pr_record_score(
        p_enrollment_id => 9999,
        p_score         => 80,
        p_message       => v_message
    );

    DBMS_OUTPUT.PUT_LINE('T11: ' || v_message);

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('STEP 4: Recalculating student GPAs');

    pr_recalculate_gpa(
        p_student_id => 1001,
        p_old_gpa    => v_old_gpa,
        p_new_gpa    => v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'T12 Student 1001: ' ||
        NVL(TO_CHAR(v_old_gpa), 'NULL') ||
        ' -> ' ||
        NVL(TO_CHAR(v_new_gpa), 'NULL')
    );

    pr_recalculate_gpa(
        p_student_id => 1010,
        p_old_gpa    => v_old_gpa,
        p_new_gpa    => v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'T13 Student 1010: ' ||
        NVL(TO_CHAR(v_old_gpa), 'NULL') ||
        ' -> ' ||
        NVL(TO_CHAR(v_new_gpa), 'NULL')
    );


    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('STEP 5: Computer Science course report');

    pr_course_report(
        p_department => 'Computer Science'
    );


    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('STEP 6: Verification');

    DBMS_OUTPUT.PUT_LINE('--- LOG COUNTS BY ACTION ---');

    FOR log_rec IN (
        SELECT actions.action,
               COUNT(registrar_log.log_id) AS total_rows
        FROM (
            SELECT 'ENROLL' AS action FROM dual
            UNION ALL
            SELECT 'ENROLL_REJECTED' FROM dual
            UNION ALL
            SELECT 'SCORE' FROM dual
            UNION ALL
            SELECT 'SCORE_REJECTED' FROM dual
            UNION ALL
            SELECT 'GPA_UPDATE' FROM dual
        ) actions
        LEFT JOIN registrar_log
            ON registrar_log.action = actions.action
           AND registrar_log.log_id > v_start_log_id
        GROUP BY actions.action
        ORDER BY actions.action
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            log_rec.action || ': ' || log_rec.total_rows
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('--- OBJECT VALIDITY CHECK ---');

    FOR object_rec IN (
        SELECT object_name,
               object_type,
               status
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
            'PR_RECALCULATE_ALL_GPAs',
            'PR_COURSE_REPORT'
        )
        AND object_type IN ('FUNCTION', 'PROCEDURE')
        ORDER BY object_type, object_name
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            object_rec.object_type || ' ' ||
            object_rec.object_name || ' : ' ||
            object_rec.status
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('STEP 7: Rolling back test changes');

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('ROLLBACK completed successfully.');

    SELECT COUNT(*)
    INTO v_enrollment_count
    FROM enrollments;

    SELECT COUNT(*)
    INTO v_test_log_count
    FROM registrar_log
    WHERE log_id > v_start_log_id;

    DBMS_OUTPUT.PUT_LINE(
        'Enrollments after rollback: ' || v_enrollment_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Test log rows after rollback: ' || v_test_log_count
    );

    DBMS_OUTPUT.PUT_LINE('==========================================');
    DBMS_OUTPUT.PUT_LINE('       REGISTRATION DAY TEST FINISHED');
    DBMS_OUTPUT.PUT_LINE('==========================================');


EXCEPTION
    WHEN OTHERS THEN

        ROLLBACK;

        DBMS_OUTPUT.PUT_LINE(
            'TEST FAILED: ' || SQLERRM
        );

        RAISE;

END;
/
