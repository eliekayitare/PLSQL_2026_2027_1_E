-- ============================================================================
-- SCRIPT  : 06_integration_test.sql
-- PURPOSE : End-to-end integration test suite (P1-P15) for Registrar Module 2.0
-- AUTHOR  : Senga Samuel Beni | ID: 24002
-- RULES   : R1-R10
-- ============================================================================

SET SERVEROUTPUT ON;

-- ----------------------------------------------------------------------------
-- Ensure clean session counters before starting test run
-- ----------------------------------------------------------------------------
EXEC registrar_pkg.reset_session;

-- ----------------------------------------------------------------------------
-- Tests P1 to P13 inside a single uncommitted transaction
-- ----------------------------------------------------------------------------
DECLARE
    v_msg        VARCHAR2(200);
    v_seats_id   NUMBER;
    v_seats_code NUMBER;
    v_p1_enr_id  enrollments.enrollment_id%TYPE;
    v_old_gpa    NUMBER;
    v_new_gpa    NUMBER;
    v_tuition_1  NUMBER;
    v_tuition_10 NUMBER;
BEGIN
    -- Prepare test conditions in current transaction (will be undone by ROLLBACK)
    UPDATE students
       SET status = 'Suspended'
     WHERE student_id = 1049;

    UPDATE courses
       SET max_students = 3
     WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('====================================================================');
    DBMS_OUTPUT.PUT_LINE('REGISTRAR MODULE 2.0 - INTEGRATION TEST SUITE (P1 - P13)');
    DBMS_OUTPUT.PUT_LINE('====================================================================');

    -- P1: enroll_student(1010, 103, ...) -> Enrolled
    registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE('P1  : ' || v_msg);

    -- P2: enroll_student(1001, 'CS101', ...) -> Rejected: ALREADY ENROLLED
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P2  : ' || v_msg);

    -- P3: enroll_student(1016, 'CS501', ...) -> Rejected: GPA TOO LOW
    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    DBMS_OUTPUT.PUT_LINE('P3  : ' || v_msg);

    -- P4: enroll_student(1049, 104, ...) -> Rejected: STUDENT NOT ACTIVE
    registrar_pkg.enroll_student(1049, 104, v_msg);
    DBMS_OUTPUT.PUT_LINE('P4  : ' || v_msg);

    -- P5: enroll_student(1020, 'ENG101', ...) -> Rejected: COURSE FULL
    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P5  : ' || v_msg);

    -- P6: enroll_student(1030, 'XX999', ...) -> Rejected: COURSE NOT FOUND
    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    DBMS_OUTPUT.PUT_LINE('P6  : ' || v_msg);

    -- P7: reg_util_pkg.seats_left(103) and seats_left('CS202') -> Both return 14
    v_seats_id   := reg_util_pkg.seats_left(103);
    v_seats_code := reg_util_pkg.seats_left('CS202');
    DBMS_OUTPUT.PUT_LINE('P7  : seats_left(103)=' || v_seats_id || ', seats_left(''CS202'')=' || v_seats_code);

    -- P8: record_score(P1 enrollment, 87.3, ...) -> Score saved: 87.5 (B)
    SELECT enrollment_id
      INTO v_p1_enr_id
      FROM enrollments
     WHERE student_id = 1010
       AND course_id  = 103;

    registrar_pkg.record_score(v_p1_enr_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('P8  : ' || v_msg || ' (enrollment_id=' || v_p1_enr_id || ')');

    -- P9: record_score(5, 105, ...) -> Rejected, score unchanged
    registrar_pkg.record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('P9  : ' || v_msg);

    -- P10: recalculate_gpa(1010, ...) -> 2.80 -> 3.05
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE(
        'P10 : ' || TO_CHAR(v_old_gpa, '0.00') || ' -> ' || TO_CHAR(v_new_gpa, '0.00')
    );

    -- P11: report_pkg.tuition_for_student(1001) and (1010) -> RWF 2,100,000 and RWF 1,500,000
    v_tuition_1  := report_pkg.tuition_for_student(1001);
    v_tuition_10 := report_pkg.tuition_for_student(1010);
    DBMS_OUTPUT.PUT_LINE(
        'P11 : 1001=' || reg_util_pkg.format_rwf(v_tuition_1) ||
        ', 1010=' || reg_util_pkg.format_rwf(v_tuition_10)
    );

    -- P12: print_session_summary -> Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1
    DBMS_OUTPUT.PUT_LINE('--- P12: Session Summary Before Reset ---');
    registrar_pkg.print_session_summary;

    -- P13: reset_session, then print_session_summary -> All counters 0
    DBMS_OUTPUT.PUT_LINE('--- P13: Session Summary After Reset ---');
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
END;
/

-- ----------------------------------------------------------------------------
-- P14: Attempt to call private routine registrar_pkg.can_enroll from outside
-- NOTE: Uncomment the block below once to capture screenshot of PLS-00302,
--       then keep it commented out so the script runs without compilation error.
-- ----------------------------------------------------------------------------
/*
DECLARE
    v_res VARCHAR2(50);
BEGIN
    v_res := registrar_pkg.can_enroll(1010, 103);
END;
/
*/

-- ----------------------------------------------------------------------------
-- P15: ROLLBACK transaction and verify database state + session state
-- ----------------------------------------------------------------------------
ROLLBACK;

SELECT COUNT(*) AS total_enrollments_after_rollback
  FROM enrollments;

SELECT COUNT(*) AS test_log_rows_after_rollback
  FROM registrar_log
 WHERE TRUNC(logged_at) = TRUNC(SYSDATE);



