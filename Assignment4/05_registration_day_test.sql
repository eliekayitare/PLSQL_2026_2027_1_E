-- AUCA INSY 8311 - Assignment 4
-- PHASE 4: Registration Day integration test
-- Run only after Phases 0-3 compile successfully.
-- This block intentionally ends with ROLLBACK so it is repeatable.
SET SERVEROUTPUT ON
SET DEFINE OFF

DECLARE
    v_message VARCHAR2(400);
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
    v_enrollment_id enrollments.enrollment_id%TYPE;
BEGIN
    -- Step 1: test conditions
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses SET max_students = 3 WHERE course_id = 115;

    -- Step 2: seven enrollment requests
    FOR r IN (
        SELECT 1010 student_id, 103 course_id FROM dual UNION ALL
        SELECT 1001, 101 FROM dual UNION ALL
        SELECT 1016, 110 FROM dual UNION ALL
        SELECT 1049, 104 FROM dual UNION ALL
        SELECT 1020, 115 FROM dual UNION ALL
        SELECT 9999, 101 FROM dual UNION ALL
        SELECT 1030, 999 FROM dual
    ) LOOP
        pr_enroll_student(r.student_id, r.course_id, v_message);
        DBMS_OUTPUT.PUT_LINE(v_message);
    END LOOP;

    -- Step 3: scores
    SELECT enrollment_id INTO v_enrollment_id
      FROM enrollments
     WHERE student_id = 1010 AND course_id = 103
       AND status = 'Active'
       AND score IS NULL
       AND ROWNUM = 1;
    pr_record_score(v_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    pr_record_score(3, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
    pr_record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    -- Step 4: GPA recalculation
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('Student 1001 GPA: ' || v_old_gpa || ' -> ' || v_new_gpa);

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('Student 1010 GPA: ' || v_old_gpa || ' -> ' || v_new_gpa);

    -- Step 5: course report
    pr_course_report('Computer Science');

    -- Step 6: log verification
    DBMS_OUTPUT.PUT_LINE('LOG COUNTS FOR THIS RUN');
    FOR x IN (SELECT action, COUNT(*) total
                FROM registrar_log
               GROUP BY action
               ORDER BY action) LOOP
        DBMS_OUTPUT.PUT_LINE(x.action || ': ' || x.total);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('INVALID OBJECTS');
    FOR x IN (SELECT object_name, object_type, status
                FROM user_objects
               WHERE object_name IN
                 ('FN_LETTER_GRADE','FN_STUDENT_NAME','FN_SEATS_LEFT',
                  'FN_STUDENT_AVERAGE','FN_CAN_ENROLL','PR_LOG_ACTION',
                  'PR_ROUND_SCORE','PR_ENROLL_STUDENT','PR_RECORD_SCORE',
                  'PR_RECALCULATE_GPA','PR_RECALCULATE_ALL_GPAS',
                  'PR_COURSE_REPORT')
                 AND status <> 'VALID') LOOP
        DBMS_OUTPUT.PUT_LINE(x.object_type || ' ' || x.object_name || ': ' || x.status);
    END LOOP;

    ROLLBACK;
END;
/

-- Step 7: verify rollback after the anonymous block has completed.
SELECT COUNT(*) AS enrollment_rows_after_rollback FROM enrollments;
SELECT COUNT(*) AS registrar_log_rows_after_rollback FROM registrar_log;

-- Expected baseline per assignment: 75 enrollment rows and no log rows.
-- Sequences are not rolled back by Oracle; gaps in sequence values are normal.
