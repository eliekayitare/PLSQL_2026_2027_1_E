-- =====================================================================
-- FILE   : 06_integration_test.sql
-- PHASE  : 5.1 - Integration Test (13 pts)
-- AUTHOR : Hornella Murerwa | ID: 28229
-- COURSE : INSY 8311 - Database Development with PL/SQL
-- =====================================================================
-- Runs all 15 test cases in ONE transaction, then ROLLBACK and verify
-- ENROLLMENTS still has 75 rows and REGISTRAR_LOG has no test rows.
-- =====================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
SET VERIFY OFF

PROMPT ==========================================================
PROMPT  PRE-TEST : prepare state (will be ROLLED BACK at the end)
PROMPT ==========================================================
UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
UPDATE courses  SET max_students = 3     WHERE course_id  = 115;

DECLARE
    v_msg       VARCHAR2(400);
    v_old_gpa   NUMBER;
    v_new_gpa   NUMBER;
    v_enr_id    enrollments.enrollment_id%TYPE;
    v_cnt       NUMBER;
    v_log_before NUMBER;
    v_log_after  NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_log_before FROM registrar_log;

    -----------------------------------------------------------------
    -- P1 : enroll by id   ->  Enrolled
    -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('--- P1 : enroll_student(1010, 103) ---');
    registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    -- Find P1 enrollment id via SQL (do not hard-code)
    SELECT enrollment_id INTO v_enr_id
    FROM   enrollments
    WHERE  student_id = 1010 AND course_id = 103;
    DBMS_OUTPUT.PUT_LINE('   (P1 enrollment_id captured = ' || v_enr_id || ')');

    -----------------------------------------------------------------
    -- P2 : already enrolled
    -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('--- P2 : enroll_student(1001, ''CS101'') ---');
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    -----------------------------------------------------------------
    -- P3 : GPA too low for 500-level
    -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('--- P3 : enroll_student(1016, ''CS501'') ---');
    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    -----------------------------------------------------------------
    -- P4 : student not Active
    -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('--- P4 : enroll_student(1049, 104) ---');
    registrar_pkg.enroll_student(1049, 104, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    -----------------------------------------------------------------
    -- P5 : course full
    -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('--- P5 : enroll_student(1020, ''ENG101'') ---');
    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    -----------------------------------------------------------------
    -- P6 : course not found
    -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('--- P6 : enroll_student(1030, ''XX999'') ---');
    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    -----------------------------------------------------------------
    -- P7 : overloaded seats_left
    -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('--- P7 : seats_left(103) and seats_left(''CS202'') ---');
    DBMS_OUTPUT.PUT_LINE('seats_left(103)     = ' || reg_util_pkg.seats_left(103));
    DBMS_OUTPUT.PUT_LINE('seats_left(''CS202'') = ' || reg_util_pkg.seats_left('CS202'));

    -----------------------------------------------------------------
    -- P8 : record_score 87.3 on P1 enrollment
    -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('--- P8 : record_score(' || v_enr_id || ', 87.3) ---');
    registrar_pkg.record_score(v_enr_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    -----------------------------------------------------------------
    -- P9 : score out of range
    -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('--- P9 : record_score(5, 105) ---');
    registrar_pkg.record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);

    -----------------------------------------------------------------
    -- P10 : recalculate GPA for 1010
    -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('--- P10 : recalculate_gpa(1010) ---');
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('Old GPA = ' || v_old_gpa || '  ->  New GPA = ' || v_new_gpa);

    -----------------------------------------------------------------
    -- P11 : tuition from report_pkg
    -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('--- P11 : tuition_for_student(1001) and (1010) ---');
    DBMS_OUTPUT.PUT_LINE('1001 : ' ||
        reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)));
    DBMS_OUTPUT.PUT_LINE('1010 : ' ||
        reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));

    -----------------------------------------------------------------
    -- P12 : session summary
    -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('--- P12 : print_session_summary ---');
    registrar_pkg.print_session_summary;

    -----------------------------------------------------------------
    -- P13 : reset then re-print
    -----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('--- P13 : reset_session then print_session_summary ---');
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
END;
/

-- =====================================================================
-- P14 : try to call private can_enroll from outside the package body.
--       This block MUST fail at compile-time (PLS-00302).
--       >>> SCREENSHOT this error, then LEAVE IT COMMENTED OUT. <<<
-- =====================================================================
--
-- DECLARE
--     v_r VARCHAR2(30);
-- BEGIN
--     v_r := registrar_pkg.can_enroll(1010, 103);
--     DBMS_OUTPUT.PUT_LINE(v_r);
-- END;
-- /

PROMPT ==========================================================
PROMPT  P15 : ROLLBACK, then prove ENROLLMENTS back to 75 rows
PROMPT        and REGISTRAR_LOG has no rows from this test.
PROMPT ==========================================================
ROLLBACK;

COLUMN label FORMAT A40
COLUMN cnt   FORMAT 9999

SELECT 'Enrollments after rollback' AS label, COUNT(*) AS cnt FROM enrollments
UNION ALL
SELECT 'Registrar_log rows',           COUNT(*) FROM registrar_log;

PROMPT ==========================================================
PROMPT  README Q3 evidence (counters survive ROLLBACK)
PROMPT ==========================================================
BEGIN
    registrar_pkg.print_session_summary;
END;
/
