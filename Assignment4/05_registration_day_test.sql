
-- ============================================================================
-- SCRIPT  : 05_registration_day_test.sql
-- Purpose : PHASE 4 - Registration day integration test
-- Author  : Hirwa Joshua | ID: 28324
-- Depends : 01 to 04
-- Note    : Everything is undone with ROLLBACK TO p4 at the end, so the
--           test leaves no changes in the data.
-- ============================================================================

SET SERVEROUTPUT ON
SET LINESIZE 200

DECLARE
    v_msg                  VARCHAR2(200);
    v_enroll_id            NUMBER;
    v_old_gpa              NUMBER;
    v_new_gpa              NUMBER;
    v_cnt                  NUMBER;
    v_initial_enrollments  NUMBER;
    v_initial_logs         NUMBER;
    v_log_start            NUMBER;
BEGIN
    SAVEPOINT p4;

    SELECT COUNT(*) INTO v_initial_enrollments
    FROM enrollments;

    SELECT COUNT(*) INTO v_initial_logs
    FROM registrar_log;

    SELECT NVL(MAX(log_id), 0) INTO v_log_start
    FROM registrar_log;

    DBMS_OUTPUT.PUT_LINE('=============================================');
    DBMS_OUTPUT.PUT_LINE('REGISTRATION DAY INTEGRATION TEST');
    DBMS_OUTPUT.PUT_LINE('=============================================');

    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- ENROLLMENT REQUESTS ---');

    FOR r IN (
        SELECT 1010 AS sid, 103 AS cid FROM dual UNION ALL
        SELECT 1001, 101 FROM dual UNION ALL
        SELECT 1016, 110 FROM dual UNION ALL
        SELECT 1049, 104 FROM dual UNION ALL
        SELECT 1020, 115 FROM dual UNION ALL
        SELECT 9999, 101 FROM dual UNION ALL
        SELECT 1030, 999 FROM dual
    ) LOOP
        pr_enroll_student(r.sid, r.cid, v_msg);

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || r.sid ||
            ' -> Course ' || r.cid ||
            ' : ' || v_msg
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- RECORDING SCORES ---');

    BEGIN
        SELECT enrollment_id
        INTO v_enroll_id
        FROM enrollments
        WHERE student_id = 1010
        AND course_id = 103;

        pr_record_score(v_enroll_id, 87.3, v_msg);

        DBMS_OUTPUT.PUT_LINE(
            'Score 87.3 for 1010/103 -> ' || v_msg
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE(
                'Score 87.3 for 1010/103 -> Enrollment not found.'
            );
    END;

    pr_record_score(3, 91.2, v_msg);

    DBMS_OUTPUT.PUT_LINE(
        'Score 91.2 for enrollment 3 -> ' || v_msg
    );

    pr_record_score(5, 105, v_msg);

    DBMS_OUTPUT.PUT_LINE(
        'Score 105 for enrollment 5 -> ' || v_msg
    );

    pr_record_score(9999, 80, v_msg);

    DBMS_OUTPUT.PUT_LINE(
        'Score 80 for enrollment 9999 -> ' || v_msg
    );

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- GPA RECALCULATIONS ---');

    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE(
        'GPA 1001 -> Old: ' || v_old_gpa ||
        ' | New: ' || v_new_gpa
    );

    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE(
        'GPA 1010 -> Old: ' || v_old_gpa ||
        ' | New: ' || v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- COURSE REPORT ---');

    pr_course_report('Computer Science');

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- LOG VERIFICATION ---');

    FOR r IN (
        SELECT a.action, COUNT(l.log_id) AS cnt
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
        ) a
        LEFT JOIN registrar_log l
            ON l.action = a.action
            AND l.log_id > v_log_start
        GROUP BY a.action
        ORDER BY a.action
    ) LOOP
        DBMS_OUTPUT.PUT_LINE(
            'Action: ' || RPAD(r.action, 20) ||
            ' Count: ' || r.cnt
        );
    END LOOP;

    SELECT COUNT(*)
    INTO v_cnt
    FROM user_objects
    WHERE status <> 'VALID'
    AND object_type IN ('FUNCTION', 'PROCEDURE');

    IF v_cnt = 0 THEN
        DBMS_OUTPUT.PUT_LINE('Object verification: All functions and procedures are VALID.');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Object verification: ' || v_cnt ||
            ' invalid function(s)/procedure(s) found.'
        );

        FOR r IN (
            SELECT object_name, object_type, status
            FROM user_objects
            WHERE status <> 'VALID'
            AND object_type IN ('FUNCTION', 'PROCEDURE')
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                r.object_type || ': ' ||
                r.object_name || ' - ' || r.status
            );
        END LOOP;
    END IF;

    ROLLBACK TO p4;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- ROLLBACK COMPLETED ---');

    SELECT COUNT(*)
    INTO v_cnt
    FROM enrollments;

    DBMS_OUTPUT.PUT_LINE(
        'Enrollments before test: ' || v_initial_enrollments
    );

    DBMS_OUTPUT.PUT_LINE(
        'Enrollments after rollback: ' || v_cnt
    );

    SELECT COUNT(*)
    INTO v_cnt
    FROM registrar_log;

    DBMS_OUTPUT.PUT_LINE(
        'Logs before test: ' || v_initial_logs
    );

    DBMS_OUTPUT.PUT_LINE(
        'Logs after rollback: ' || v_cnt
    );

    IF v_cnt = v_initial_logs
       AND v_initial_logs >= 0 THEN
        DBMS_OUTPUT.PUT_LINE('Rollback verification: SUCCESS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Rollback verification: FAILED');
    END IF;

    IF v_initial_enrollments = v_cnt - v_initial_logs + v_initial_logs
       AND v_cnt = v_initial_logs THEN
        DBMS_OUTPUT.PUT_LINE('Log records successfully restored.');
    END IF;

    DBMS_OUTPUT.PUT_LINE('=============================================');

END;
/
