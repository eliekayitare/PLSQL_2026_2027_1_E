-- ============================================================================
-- SCRIPT  : 06_integration_test.sql
-- PURPOSE : Phase 5.1 - End-to-End Integration Test for Registrar Module 2.0
-- AUTHOR  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ============================================================================

SET DEFINE OFF;
SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 200;
SET PAGESIZE 100;

DECLARE
    v_msg         VARCHAR2(200);
    v_p1_enr_id   enrollments.enrollment_id%TYPE;
    v_seats_id    NUMBER;
    v_seats_code  NUMBER;
    v_old_gpa     students.gpa%TYPE;
    v_new_gpa     students.gpa%TYPE;
    v_tuition_1   NUMBER;
    v_tuition_2   NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('================================================================');
    DBMS_OUTPUT.PUT_LINE('AUCA REGISTRAR MODULE 2.0 - INTEGRATION TEST (P1 - P15)');
    DBMS_OUTPUT.PUT_LINE('================================================================');

    -- Reset counters cleanly before starting the test suite
    registrar_pkg.reset_session;

    -- Prepare test conditions in this single transaction
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses  SET max_students = 3     WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('Setup: Student 1049 set to Suspended; Course 115 max_students set to 3.');

    -- P1: Enroll active student 1010 in course 103 (by course_id)
    registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE('P1  : ' || v_msg);

    -- P2: Enroll student 1001 in CS101 (by course_code) -> already enrolled
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P2  : ' || v_msg);

    -- P3: Enroll student 1016 in CS501 (by course_code) -> GPA too low (2.70 < 3.00)
    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    DBMS_OUTPUT.PUT_LINE('P3  : ' || v_msg);

    -- P4: Enroll suspended student 1049 in course 104 (by course_id) -> not active
    registrar_pkg.enroll_student(1049, 104, v_msg);
    DBMS_OUTPUT.PUT_LINE('P4  : ' || v_msg);

    -- P5: Enroll student 1020 in ENG101 (by course_code) -> course full
    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P5  : ' || v_msg);

    -- P6: Enroll student 1030 in XX999 (by course_code) -> course not found
    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    DBMS_OUTPUT.PUT_LINE('P6  : ' || v_msg);

    -- P7: Overloaded reg_util_pkg.seats_left(103) and seats_left('CS202')
    v_seats_id   := reg_util_pkg.seats_left(103);
    v_seats_code := reg_util_pkg.seats_left('CS202');
    DBMS_OUTPUT.PUT_LINE('P7  : seats_left(103)=' || v_seats_id ||
                         ', seats_left(''CS202'')=' || v_seats_code);

    -- P8: Find P1 enrollment ID via SQL and record score 87.3 (rounds to 87.5 -> B)
    SELECT enrollment_id
    INTO   v_p1_enr_id
    FROM   enrollments
    WHERE  student_id = 1010
    AND    course_id  = 103;

    registrar_pkg.record_score(v_p1_enr_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('P8  : (enrollment_id=' || v_p1_enr_id || ') ' || v_msg);

    -- P9: Record invalid score 105 for enrollment 5 -> rejected
    registrar_pkg.record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('P9  : ' || v_msg);

    -- P10: Recalculate GPA of student 1010 (2.80 -> 3.05)
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('P10 : GPA ' || TO_CHAR(v_old_gpa, 'FM990.00') ||
                         ' -> ' || TO_CHAR(v_new_gpa, 'FM990.00'));

    -- P11: Tuition for students 1001 and 1010
    v_tuition_1 := report_pkg.tuition_for_student(1001);
    v_tuition_2 := report_pkg.tuition_for_student(1010);
    DBMS_OUTPUT.PUT_LINE('P11 : 1001=' || reg_util_pkg.format_rwf(v_tuition_1) ||
                         ', 1010=' || reg_util_pkg.format_rwf(v_tuition_2));

    -- P12: Print session summary before ROLLBACK
    DBMS_OUTPUT.PUT_LINE('P12 : Session summary before ROLLBACK:');
    registrar_pkg.print_session_summary;

    -- Rollback the test transaction
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('--- ROLLBACK executed ---');

    -- README Q3 check: print session summary after ROLLBACK (before reset_session)
    DBMS_OUTPUT.PUT_LINE('Post-ROLLBACK (before reset_session):');
    registrar_pkg.print_session_summary;

    -- P13: Reset session counters and print summary again
    DBMS_OUTPUT.PUT_LINE('P13 : Resetting session counters...');
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
END;
/

-- P14: Attempt to call private function registrar_pkg.can_enroll from outside
-- Tested separately to confirm PLS-00302: component 'CAN_ENROLL' must be declared,
-- then commented out so this script executes cleanly end-to-end.
/*
DECLARE
    v_res VARCHAR2(50);
BEGIN
    v_res := registrar_pkg.can_enroll(1010, 103);
    DBMS_OUTPUT.PUT_LINE(v_res);
END;
/
*/

-- P15: Verify with SQL after ROLLBACK that ENROLLMENTS is back to 75 rows
-- and REGISTRAR_LOG has no rows from the test.
SELECT (SELECT COUNT(*) FROM enrollments)   AS enrollments_count,
       (SELECT COUNT(*) FROM registrar_log) AS registrar_log_count
FROM   dual;
