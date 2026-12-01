-- ===========================================
-- SCRIPT  : 06_integration_test.sql
-- Phase   : 5.1 - Integration test (one transaction, then ROLLBACK)
-- Purpose : prove that Registrar Module 2.0 still follows R1-R10
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET AUTOCOMMIT OFF
SET LINESIZE 200
SET PAGESIZE 100
COLUMN tuition_text FORMAT A16
COLUMN status       FORMAT A12

VARIABLE g_log_start   NUMBER
VARIABLE g_enr_before  NUMBER

PROMPT ===== Preparation: remember the starting point =====

BEGIN
    SELECT NVL(MAX(log_id), 0) INTO :g_log_start  FROM registrar_log;
    SELECT COUNT(*)            INTO :g_enr_before FROM enrollments;
    DBMS_OUTPUT.PUT_LINE('Enrollments before test : ' || :g_enr_before);
    DBMS_OUTPUT.PUT_LINE('Last log_id before test : ' || :g_log_start);
    registrar_pkg.reset_session;
END;
/

PROMPT ===== Preparation: test conditions =====

UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
UPDATE courses  SET max_students = 3     WHERE course_id  = 115;

SELECT student_id, status FROM students WHERE student_id = 1049;
SELECT course_id, course_code, max_students FROM courses WHERE course_id = 115;

PROMPT ===== P1: enroll_student(1010, 103) - expected Enrolled =====

DECLARE
    v_msg VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE('P1: ' || v_msg);
END;
/

PROMPT ===== P2 to P6: rejected enrollments =====

DECLARE
    v_msg VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P2: ' || v_msg);

    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    DBMS_OUTPUT.PUT_LINE('P3: ' || v_msg);

    registrar_pkg.enroll_student(1049, 104, v_msg);
    DBMS_OUTPUT.PUT_LINE('P4: ' || v_msg);

    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P5: ' || v_msg);

    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    DBMS_OUTPUT.PUT_LINE('P6: ' || v_msg);
END;
/

PROMPT ===== P7: seats_left by ID and by code - expected 14 and 14 =====

SELECT reg_util_pkg.seats_left(103)     AS seats_by_id,
       reg_util_pkg.seats_left('CS202') AS seats_by_code
FROM   dual;

PROMPT ===== P8: record_score(P1 enrollment, 87.3) - expected Score saved: 87.5 (B) =====

DECLARE
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_msg           VARCHAR2(400);
BEGIN
    SELECT MAX(enrollment_id)
    INTO   v_enrollment_id
    FROM   enrollments
    WHERE  student_id = 1010
    AND    course_id  = 103;

    DBMS_OUTPUT.PUT_LINE('P1 enrollment_id found with SQL: ' || v_enrollment_id);
    registrar_pkg.record_score(v_enrollment_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('P8: ' || v_msg);
END;
/

PROMPT ===== P9: record_score(5, 105) - expected Rejected, score unchanged =====

DECLARE
    v_before enrollments.score%TYPE;
    v_after  enrollments.score%TYPE;
    v_msg    VARCHAR2(400);
BEGIN
    SELECT score INTO v_before FROM enrollments WHERE enrollment_id = 5;
    registrar_pkg.record_score(5, 105, v_msg);
    SELECT score INTO v_after  FROM enrollments WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE('P9: ' || v_msg);
    DBMS_OUTPUT.PUT_LINE('    score before = ' || NVL(TO_CHAR(v_before), 'NULL')
                         || ', score after = ' || NVL(TO_CHAR(v_after), 'NULL'));

    IF (v_before = v_after) OR (v_before IS NULL AND v_after IS NULL) THEN
        DBMS_OUTPUT.PUT_LINE('    score unchanged: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('    score unchanged: NO');
    END IF;
END;
/

PROMPT ===== P10: recalculate_gpa(1010) - expected 2.80 -> 3.05 =====

DECLARE
    v_old NUMBER;
    v_new NUMBER;
BEGIN
    registrar_pkg.recalculate_gpa(1010, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('P10: ' || TO_CHAR(v_old, 'FM0.00') || ' -> ' || TO_CHAR(v_new, 'FM0.00'));
END;
/

PROMPT ===== P11: tuition for 1001 and 1010 - expected RWF 2,100,000 and RWF 1,500,000 =====

SELECT student_id,
       report_pkg.tuition_for_student(student_id)                          AS tuition,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(student_id)) AS tuition_text
FROM   students
WHERE  student_id IN (1001, 1010)
ORDER BY student_id;

PROMPT ===== P12: print_session_summary - expected 1 / 5 / 1 / 1 / 1 =====

BEGIN
    registrar_pkg.print_session_summary;
END;
/

PROMPT ===== P14: can_enroll is private - expected PLS-00302 =====
PROMPT (Remove the -- in front of the 4 lines below, run them, take the screenshot,
PROMPT  then put the -- back so the script runs without error.)

-- BEGIN
--     DBMS_OUTPUT.PUT_LINE(registrar_pkg.can_enroll(1010, 103));
-- END;
-- /

PROMPT ===== ROLLBACK: undo every change made by the test =====

ROLLBACK;

PROMPT ===== P15: after ROLLBACK - expected 75 enrollments, no test rows in REGISTRAR_LOG =====

SELECT COUNT(*)        AS enrollments_now,
       :g_enr_before   AS enrollments_before
FROM   enrollments;

SELECT COUNT(*) AS test_rows_in_log
FROM   registrar_log
WHERE  log_id > :g_log_start;

SELECT student_id, status FROM students WHERE student_id = 1049;
SELECT course_id, max_students FROM courses WHERE course_id = 115;
SELECT student_id, gpa FROM students WHERE student_id = 1010;

PROMPT ===== README question 3: summary after ROLLBACK, before reset_session =====

BEGIN
    registrar_pkg.print_session_summary;
END;
/

PROMPT ===== P13: reset_session, then print_session_summary - expected all 0 =====

BEGIN
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
END;
/