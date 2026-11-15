
SET SERVEROUTPUT ON;

DECLARE
    v_message       VARCHAR2(400);
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_old_gpa       students.gpa%TYPE;
    v_new_gpa       students.gpa%TYPE;
    v_start_log_id  registrar_log.log_id%TYPE;
BEGIN
    -- Record the log ID before this test begins
    SELECT NVL(MAX(log_id), 0)
      INTO v_start_log_id
      FROM registrar_log;

    DBMS_OUTPUT.PUT_LINE('===== PHASE 4: REGISTRATION DAY =====');

    -- STEP 1: Set test conditions
    UPDATE students
       SET status = 'Suspended'
     WHERE student_id = 1049;

    UPDATE courses
       SET max_students = 3
     WHERE course_id = 115;

    -- STEP 2: Test the seven enrollment requests
    DBMS_OUTPUT.PUT_LINE('--- STEP 2: ENROLLMENT TESTS ---');

    FOR r IN (
        SELECT 1010 AS student_id, 103 AS course_id FROM dual
        UNION ALL SELECT 1001, 101 FROM dual
        UNION ALL SELECT 1016, 110 FROM dual
        UNION ALL SELECT 1049, 104 FROM dual
        UNION ALL SELECT 1020, 115 FROM dual
        UNION ALL SELECT 9999, 101 FROM dual
        UNION ALL SELECT 1030, 999 FROM dual
    ) LOOP
        pr_enroll_student(
            p_student_id => r.student_id,
            p_course_id  => r.course_id,
            p_message    => v_message
        );

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || r.student_id ||
            ', Course ' || r.course_id ||
            ': ' || v_message
        );
    END LOOP;

    -- STEP 3: Test score recording
    DBMS_OUTPUT.PUT_LINE('--- STEP 3: SCORE TESTS ---');

    -- T8: Find the enrollment created for student 1010 in course 103
    SELECT MAX(enrollment_id)
      INTO v_enrollment_id
      FROM enrollments
     WHERE student_id = 1010
       AND course_id = 103;

    IF v_enrollment_id IS NOT NULL THEN
        pr_record_score(v_enrollment_id, 87.3, v_message);
        DBMS_OUTPUT.PUT_LINE('T8: ' || v_message);
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'T8: No enrollment found for student 1010 in course 103'
        );
    END IF;

    -- T9: Score 91.2 for enrollment 3
    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE('T9: ' || v_message);

    -- T10: Invalid score 105 for enrollment 5
    pr_record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE('T10: ' || v_message);

    -- T11: Non-existent enrollment 9999
    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE('T11: ' || v_message);

    -- STEP 4: Recalculate GPA
    DBMS_OUTPUT.PUT_LINE('--- STEP 4: GPA TESTS ---');

    SELECT gpa INTO v_old_gpa
      FROM students
     WHERE student_id = 1001;

    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE(
        'T12 Student 1001 GPA: ' ||
        TO_CHAR(v_old_gpa) || ' -> ' || TO_CHAR(v_new_gpa)
    );

    SELECT gpa INTO v_old_gpa
      FROM students
     WHERE student_id = 1010;

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE(
        'T13 Student 1010 GPA: ' ||
        TO_CHAR(v_old_gpa) || ' -> ' || TO_CHAR(v_new_gpa)
    );

    -- STEP 5: Course report
    DBMS_OUTPUT.PUT_LINE('--- STEP 5: COURSE REPORT ---');
    pr_course_report('Computer Science');

    -- STEP 6: Count only log rows created by this test
    DBMS_OUTPUT.PUT_LINE('--- T14: LOG COUNTS FOR THIS RUN ---');

    FOR r IN (
        SELECT actions.action,
               COUNT(logs.log_id) AS action_count
          FROM (
              SELECT 'ENROLL' AS action FROM dual
              UNION ALL SELECT 'ENROLL_REJECTED' FROM dual
              UNION ALL SELECT 'SCORE' FROM dual
              UNION ALL SELECT 'SCORE_REJECTED' FROM dual
              UNION ALL SELECT 'GPA_UPDATE' FROM dual
          ) actions
          LEFT JOIN registrar_log logs
            ON logs.action = actions.action
           AND logs.log_id > v_start_log_id
         GROUP BY actions.action
         ORDER BY actions.action
    ) LOOP
        DBMS_OUTPUT.PUT_LINE(
            r.action || ': ' || r.action_count
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('--- VALID FUNCTIONS AND PROCEDURES ---');

    FOR r IN (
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
         ORDER BY object_type, object_name
    ) LOOP
        DBMS_OUTPUT.PUT_LINE(
            r.object_type || ' ' || r.object_name ||
            ': ' || r.status
        );
    END LOOP;

    -- STEP 7: Undo all test data changes
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('--- T15: ROLLBACK COMPLETED ---');
END;
/

-- Verify the database after the rollback
SELECT COUNT(*) AS enrollment_count_after_rollback
FROM enrollments;

SELECT COUNT(*) AS remaining_test_log_rows
FROM registrar_log
WHERE log_id > (
    SELECT NVL(MAX(log_id), 0)
    FROM registrar_log
);
