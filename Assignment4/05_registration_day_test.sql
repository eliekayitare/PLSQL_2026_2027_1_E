SET SERVEROUTPUT ON;


-- ============================================================
-- REGISTRATION DAY TEST
-- All test changes will be rolled back.
-- ============================================================

SAVEPOINT phase4_test_start;


DECLARE

    v_message VARCHAR2(200);

    v_new_enrollment_id enrollments.enrollment_id%TYPE;

    v_start_enrollment_id NUMBER;
    v_start_log_id NUMBER;

    v_initial_enrollment_count NUMBER;
    v_initial_log_count NUMBER;

    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;

    v_enroll_count NUMBER := 0;
    v_rejected_count NUMBER := 0;
    v_score_count NUMBER := 0;
    v_score_rejected_count NUMBER := 0;
    v_gpa_count NUMBER := 0;


    -- Seven registration requests.
    CURSOR c_requests IS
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
        SELECT 1030, 999 FROM dual;


BEGIN

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('================================================');
    DBMS_OUTPUT.PUT_LINE('          REGISTRATION DAY SIMULATION');
    DBMS_OUTPUT.PUT_LINE('          AUCA REGISTRAR MODULE');
    DBMS_OUTPUT.PUT_LINE('          Djamaladine Salim - 25962');
    DBMS_OUTPUT.PUT_LINE('================================================');


    SELECT COUNT(*)
    INTO v_initial_enrollment_count
    FROM enrollments;

    SELECT COUNT(*)
    INTO v_initial_log_count
    FROM registrar_log;

    SELECT NVL(MAX(enrollment_id), 0)
    INTO v_start_enrollment_id
    FROM enrollments;

    SELECT NVL(MAX(log_id), 0)
    INTO v_start_log_id
    FROM registrar_log;


    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('INITIAL DATABASE STATE');

    DBMS_OUTPUT.PUT_LINE(
        'Initial enrollments: ' || v_initial_enrollment_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Initial registrar logs: ' || v_initial_log_count
    );


    -- ========================================================
    -- STEP 1: PREPARE REGISTRATION CONDITIONS
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('STEP 1: PREPARE REGISTRATION CONDITIONS');

    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE(
        'Student 1049 temporarily set to Suspended.'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Course 115 maximum capacity temporarily set to 3.'
    );


    -- ========================================================
    -- STEP 2: PROCESS SEVEN ENROLLMENT REQUESTS
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('STEP 2: ENROLLMENT REQUESTS');
    DBMS_OUTPUT.PUT_LINE('------------------------------------------------');


    FOR r_request IN c_requests LOOP

        pr_enroll_student(
            r_request.student_id,
            r_request.course_id,
            v_message
        );

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || r_request.student_id ||
            ' | Course ' || r_request.course_id ||
            ' | ' || v_message
        );

    END LOOP;


    SELECT MAX(enrollment_id)
    INTO v_new_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103
      AND enrollment_id > v_start_enrollment_id;


    DBMS_OUTPUT.PUT_LINE(' ');

    DBMS_OUTPUT.PUT_LINE(
        'New enrollment ID for student 1010/course 103: ' ||
        NVL(TO_CHAR(v_new_enrollment_id), 'NOT FOUND')
    );


    -- ========================================================
    -- STEP 3: RECORD FOUR SCORE SCENARIOS
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('STEP 3: SCORE RECORDING');
    DBMS_OUTPUT.PUT_LINE('------------------------------------------------');


    IF v_new_enrollment_id IS NOT NULL THEN

        pr_record_score(
            v_new_enrollment_id,
            87.3,
            v_message
        );

        DBMS_OUTPUT.PUT_LINE(
            'T8 - New enrollment: ' || v_message
        );

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'T8 - New enrollment not found; score not recorded.'
        );

    END IF;


    pr_record_score(
        3,
        91.2,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(
        'T9 - Enrollment 3: ' || v_message
    );


    pr_record_score(
        5,
        105,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(
        'T10 - Enrollment 5: ' || v_message
    );


    pr_record_score(
        9999,
        80,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(
        'T11 - Enrollment 9999: ' || v_message
    );


    -- ========================================================
    -- STEP 4: RECALCULATE STUDENT GPAs
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('STEP 4: GPA RECALCULATION');
    DBMS_OUTPUT.PUT_LINE('------------------------------------------------');


    pr_recalculate_gpa(
        1001,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'T12 - Student 1001: ' ||
        NVL(TO_CHAR(v_old_gpa), 'NULL') ||
        ' -> ' ||
        NVL(TO_CHAR(v_new_gpa), 'NULL')
    );


    pr_recalculate_gpa(
        1010,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'T13 - Student 1010: ' ||
        NVL(TO_CHAR(v_old_gpa), 'NULL') ||
        ' -> ' ||
        NVL(TO_CHAR(v_new_gpa), 'NULL')
    );


    -- ========================================================
    -- STEP 5: COMPUTER SCIENCE COURSE REPORT
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('STEP 5: COMPUTER SCIENCE COURSE REPORT');

    pr_course_report('Computer Science');


    -- ========================================================
    -- STEP 6: REGISTRAR LOG VERIFICATION
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('STEP 6: REGISTRAR LOG COUNTS');
    DBMS_OUTPUT.PUT_LINE('------------------------------------------------');


    SELECT COUNT(*)
    INTO v_enroll_count
    FROM registrar_log
    WHERE log_id > v_start_log_id
      AND action = 'ENROLL';


    SELECT COUNT(*)
    INTO v_rejected_count
    FROM registrar_log
    WHERE log_id > v_start_log_id
      AND action = 'ENROLL_REJECTED';


    SELECT COUNT(*)
    INTO v_score_count
    FROM registrar_log
    WHERE log_id > v_start_log_id
      AND action = 'SCORE';


    SELECT COUNT(*)
    INTO v_score_rejected_count
    FROM registrar_log
    WHERE log_id > v_start_log_id
      AND action = 'SCORE_REJECTED';


    SELECT COUNT(*)
    INTO v_gpa_count
    FROM registrar_log
    WHERE log_id > v_start_log_id
      AND action = 'GPA_UPDATE';


    DBMS_OUTPUT.PUT_LINE(
        'ENROLL: ' || v_enroll_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'ENROLL_REJECTED: ' || v_rejected_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'SCORE: ' || v_score_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'SCORE_REJECTED: ' || v_score_rejected_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'GPA_UPDATE: ' || v_gpa_count
    );


    -- Expected counts for comparison.
    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('EXPECTED LOG COUNTS');
    DBMS_OUTPUT.PUT_LINE('ENROLL: 1');
    DBMS_OUTPUT.PUT_LINE('ENROLL_REJECTED: 6');
    DBMS_OUTPUT.PUT_LINE('SCORE: 2');
    DBMS_OUTPUT.PUT_LINE('SCORE_REJECTED: 2');
    DBMS_OUTPUT.PUT_LINE('GPA_UPDATE: 2');


    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('REGISTRATION DAY SIMULATION COMPLETED.');

END;
/


-- ============================================================
-- STEP 7: ROLLBACK ALL REGISTRATION-DAY CHANGES
-- ============================================================

ROLLBACK TO phase4_test_start;


-- ============================================================
-- STEP 8: VERIFY ENROLLMENTS AFTER ROLLBACK
-- ============================================================

PROMPT
PROMPT ============================================
PROMPT ENROLLMENT COUNT AFTER ROLLBACK
PROMPT ============================================

SELECT COUNT(*) AS ENROLLMENT_COUNT_AFTER_ROLLBACK
FROM enrollments;


-- ============================================================
-- STEP 9: VERIFY REGISTRAR LOG AFTER ROLLBACK
-- ============================================================

PROMPT
PROMPT ============================================
PROMPT REGISTRAR LOG COUNT AFTER ROLLBACK
PROMPT ============================================

SELECT COUNT(*) AS LOG_COUNT_AFTER_ROLLBACK
FROM registrar_log;


-- ============================================================
-- STEP 10: VERIFY STUDENT 1049 WAS RESTORED
-- ============================================================

PROMPT
PROMPT ============================================
PROMPT STUDENT STATUS AFTER ROLLBACK
PROMPT ============================================

SELECT student_id, status
FROM students
WHERE student_id = 1049;


-- ============================================================
-- STEP 11: VERIFY COURSE 115 WAS RESTORED
-- ============================================================

PROMPT
PROMPT ============================================
PROMPT COURSE CAPACITY AFTER ROLLBACK
PROMPT ============================================

SELECT course_id, course_code, max_students
FROM courses
WHERE course_id = 115;


-- ============================================================
-- STEP 12: VERIFY ALL FUNCTIONS AND PROCEDURES
-- ============================================================

PROMPT
PROMPT ============================================
PROMPT ALL FUNCTION AND PROCEDURE STATUS
PROMPT ============================================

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


-- ============================================================
-- STEP 13: CHECK COMPILATION ERRORS
-- ============================================================

PROMPT
PROMPT ============================================
PROMPT FUNCTION AND PROCEDURE ERRORS
PROMPT ============================================

SELECT name, type, line, position, text
FROM user_errors
WHERE name IN (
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
ORDER BY name, sequence;