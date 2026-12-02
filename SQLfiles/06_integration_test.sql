
SET SERVEROUTPUT ON



VARIABLE g_log_max NUMBER
BEGIN
    SELECT NVL(MAX(log_id), 0) INTO :g_log_max FROM registrar_log;
END;
/


-- Test conditions + P1 to P12 (one transaction, no COMMIT)
DECLARE
    v_msg    VARCHAR2(400);
    v_old    NUMBER;
    v_new    NUMBER;
    v_enr_id enrollments.enrollment_id%TYPE;
BEGIN
    -- start from clean counters (earlier tests in this session
    -- may have left values behind)
    registrar_pkg.reset_session;

    -- test conditions
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses  SET max_students = 3     WHERE course_id  = 115;

    -- P1 to P6: enrollment requests
    registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE('P1  ' || v_msg);
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P2  ' || v_msg);
    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    DBMS_OUTPUT.PUT_LINE('P3  ' || v_msg);
    registrar_pkg.enroll_student(1049, 104, v_msg);
    DBMS_OUTPUT.PUT_LINE('P4  ' || v_msg);
    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P5  ' || v_msg);
    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    DBMS_OUTPUT.PUT_LINE('P6  ' || v_msg);

    -- P7: both versions of seats_left
    DBMS_OUTPUT.PUT_LINE('P7  seats_left(103) = '
        || reg_util_pkg.seats_left(103)
        || ', seats_left(''CS202'') = '
        || reg_util_pkg.seats_left('CS202'));

    -- P8: score for the enrollment created in P1 (found with SQL)
    SELECT enrollment_id INTO v_enr_id
    FROM   enrollments
    WHERE  student_id = 1010 AND course_id = 103;

    registrar_pkg.record_score(v_enr_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('P8  ' || v_msg);

    -- P9: out-of-range score
    registrar_pkg.record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('P9  ' || v_msg);

    -- P10: GPA of 1010
    registrar_pkg.recalculate_gpa(1010, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('P10 GPA 1010: ' || TO_CHAR(v_old, 'FM0.00')
        || ' -> ' || TO_CHAR(v_new, 'FM0.00'));

    -- P11: tuition
    DBMS_OUTPUT.PUT_LINE('P11 tuition 1001 = '
        || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001))
        || ', tuition 1010 = '
        || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));

    -- P12: session summary
    DBMS_OUTPUT.PUT_LINE('P12');
    registrar_pkg.print_session_summary;
END;
/

-- Log rows written by this run, per action (before ROLLBACK)
SELECT action, COUNT(*) AS rows_logged
FROM   registrar_log
WHERE  log_id > :g_log_max
GROUP  BY action
ORDER  BY action;

-- -------------------------------------------
-- P14: a private routine cannot be called from outside.
-- Remove the /* */ once, run it, screenshot the PLS-00302 error,
-- then put the comment back so the script runs without errors.
-- -------------------------------------------
/*
DECLARE
    v_result VARCHAR2(30);
BEGIN
    v_result := registrar_pkg.can_enroll(1010, 103);
END;
/

*/
-- -------------------------------------------
-- Undo everything the test did
-- -------------------------------------------
ROLLBACK;

-- P15: back to 75 enrollments, no test rows in the log
SELECT COUNT(*) AS enrollments_after FROM enrollments;

SELECT COUNT(*) AS test_log_rows_left
FROM   registrar_log
WHERE  log_id > :g_log_max;

-- README question 3: summary AFTER the rollback, BEFORE reset
BEGIN
    DBMS_OUTPUT.PUT_LINE('Summary after ROLLBACK (before reset):');
    registrar_pkg.print_session_summary;
END;
/

-- P13: reset, then summary again
BEGIN
    registrar_pkg.reset_session;
    DBMS_OUTPUT.PUT_LINE('P13 after reset_session:');
    registrar_pkg.print_session_summary;
END;
/