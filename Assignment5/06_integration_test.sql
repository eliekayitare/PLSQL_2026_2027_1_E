
/*
===============================================================================
ASSIGNMENT 5: REGISTRAR MODULE 2.0 – PACKAGES
PHASE 5.1: INTEGRATION TESTING
FILE: 06_integration_test.sql

PURPOSE:
Test the integration of REGISTRAR_PKG, REG_UTIL_PKG,
REG_CONSTANTS_PKG and REPORT_PKG.

TESTS:
P1-P6: Enrollment success and rejection scenarios
P7:    Seats-left function overloads
P8-P9: Score recording and validation
P10:   GPA recalculation
P11:   Tuition calculations
P12:   Session summary
P13:   Reset session counters
P14:   Private helper accessibility (tested separately)
P15:   Transaction rollback verification

IMPORTANT:
All database changes made by this test are rolled back.
No COMMIT is performed.
===============================================================================
*/

SET SERVEROUTPUT ON;

DECLARE
    v_message          VARCHAR2(4000);
    v_enrollment_id    NUMBER;
    v_seats_id         NUMBER;
    v_seats_code       NUMBER;
    v_old_gpa          NUMBER;
    v_new_gpa          NUMBER;
    v_tuition_1001     NUMBER;
    v_tuition_1010     NUMBER;
    v_initial_logs     NUMBER;
    v_initial_log_id   NUMBER;
    v_enrollment_count NUMBER;
    v_test_log_count   NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('==============================================');
    DBMS_OUTPUT.PUT_LINE('PHASE 5.1 - INTEGRATION TESTING');
    DBMS_OUTPUT.PUT_LINE('==============================================');

    /*
      Capture the original database state before testing.
    */
    SELECT COUNT(*), NVL(MAX(log_id), 0)
    INTO v_initial_logs, v_initial_log_id
    FROM registrar_log;

    SELECT COUNT(*)
    INTO v_enrollment_count
    FROM enrollments;

    DBMS_OUTPUT.PUT_LINE('Initial enrollment count: ' || v_enrollment_count);
    DBMS_OUTPUT.PUT_LINE('Initial log count: ' || v_initial_logs);

    /*
      Clear package session counters before starting the tests.
    */
    registrar_pkg.reset_session;

    /*
      Prepare the required integration test conditions.
    */
    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- P1: Successful enrollment ---');

    registrar_pkg.enroll_student(1010, 103, v_message);
    DBMS_OUTPUT.PUT_LINE('P1: ' || v_message);

    /*
      Retrieve the enrollment ID created by P1.
      Do not hardcode the generated enrollment ID.
    */
    SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103
      AND status = 'Active';

    DBMS_OUTPUT.PUT_LINE('P1 enrollment ID: ' || v_enrollment_id);

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- P2: Duplicate enrollment ---');

    registrar_pkg.enroll_student(1001, 'CS101', v_message);
    DBMS_OUTPUT.PUT_LINE('P2: ' || v_message);

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- P3: GPA too low ---');

    registrar_pkg.enroll_student(1016, 'CS501', v_message);
    DBMS_OUTPUT.PUT_LINE('P3: ' || v_message);

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- P4: Student not active ---');

    registrar_pkg.enroll_student(1049, 104, v_message);
    DBMS_OUTPUT.PUT_LINE('P4: ' || v_message);

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- P5: Course full ---');

    registrar_pkg.enroll_student(1020, 'ENG101', v_message);
    DBMS_OUTPUT.PUT_LINE('P5: ' || v_message);

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- P6: Course not found ---');

    registrar_pkg.enroll_student(1030, 'XX999', v_message);
    DBMS_OUTPUT.PUT_LINE('P6: ' || v_message);

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- P7: Seats-left function overloads ---');

    v_seats_id := reg_util_pkg.seats_left(103);
    v_seats_code := reg_util_pkg.seats_left('CS202');

    DBMS_OUTPUT.PUT_LINE('Seats left by course ID 103: ' || v_seats_id);
    DBMS_OUTPUT.PUT_LINE('Seats left by course code CS202: ' || v_seats_code);

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- P8: Valid score recording ---');

    registrar_pkg.record_score(
        v_enrollment_id,
        87.3,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P8: ' || v_message);

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- P9: Invalid score recording ---');

    registrar_pkg.record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE('P9: ' || v_message);

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- P10: GPA recalculation ---');

    registrar_pkg.recalculate_gpa(
        1010,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'P10 Student 1010 GPA: ' ||
        TO_CHAR(v_old_gpa, 'FM990D00') ||
        ' -> ' ||
        TO_CHAR(v_new_gpa, 'FM990D00')
    );

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- P11: Tuition calculations ---');

    v_tuition_1001 := report_pkg.tuition_for_student(1001);
    v_tuition_1010 := report_pkg.tuition_for_student(1010);

    DBMS_OUTPUT.PUT_LINE(
        'P11 Alice Johnson (1001): RWF ' ||
        TO_CHAR(v_tuition_1001, 'FM999G999G999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'P11 Jack Anderson (1010): RWF ' ||
        TO_CHAR(v_tuition_1010, 'FM999G999G999')
    );

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- P12: Session summary ---');

    registrar_pkg.print_session_summary;

    /*
      P14 is intentionally tested separately.
      Uncommenting and executing the private call should produce
      PLS-00302 because CAN_ENROLL is private.

      registrar_pkg.can_enroll(1010, 103);
    */

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- P15: Rollback database changes ---');

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('Database transaction rolled back.');

    /*
      Verify that the original database state has been restored.
    */
    SELECT COUNT(*)
    INTO v_enrollment_count
    FROM enrollments;

    SELECT COUNT(*)
    INTO v_test_log_count
    FROM registrar_log
    WHERE log_id > v_initial_log_id;

    DBMS_OUTPUT.PUT_LINE(
        'Enrollment count after rollback: ' || v_enrollment_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'New test log rows after rollback: ' || v_test_log_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Original log count before testing: ' || v_initial_logs
    );

    SELECT COUNT(*)
INTO v_initial_logs
FROM registrar_log;

DBMS_OUTPUT.PUT_LINE(
    'Log count after rollback: ' || v_initial_logs
);

    /*
      Package counters are session state, not transactional data.
      Therefore, rollback does not automatically reset them.
    */
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- Session summary after rollback ---');

    registrar_pkg.print_session_summary;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- P13: Reset session counters ---');

    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '==============================================');
    DBMS_OUTPUT.PUT_LINE('INTEGRATION TEST SCRIPT COMPLETED');
    DBMS_OUTPUT.PUT_LINE('==============================================');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('ERROR: ' || SQLERRM);
        DBMS_OUTPUT.PUT_LINE('Transaction rolled back.');
        RAISE;
END;
/

/*
P14: Verification of private procedure encapsulation.

The external call was executed separately and produced
PLS-00302, confirming that CAN_ENROLL is private.

The test call is commented out so the complete integration
script can execute successfully.
*/

BEGIN
    registrar_pkg.can_enroll(1010, 103);
END;
/