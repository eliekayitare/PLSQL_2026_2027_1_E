
-- ============================================================
-- FILE: 06_integration_test.sql
-- PROJECT: Registrar Module 2.0
-- PURPOSE: Integration testing of all four packages.
-- RULES: R1-R10
-- IMPORTANT: All database changes are rolled back.
-- Author  : [SHEMA CEDRIC] ID  : [29545]
-- ============================================================

SET SERVEROUTPUT ON;
SET FEEDBACK ON;

DECLARE

    v_message VARCHAR2(400);

    v_enrollment_id NUMBER;

    v_old_gpa NUMBER;
    v_new_gpa NUMBER;

    v_seats_id  NUMBER;
    v_seats_code NUMBER;

    v_tuition_1001 NUMBER;
    v_tuition_1010 NUMBER;

    v_initial_count NUMBER;
    v_final_count NUMBER;

    v_initial_log_id NUMBER;
    v_test_log_count NUMBER;

BEGIN

    DBMS_OUTPUT.PUT_LINE('==========================================');
    DBMS_OUTPUT.PUT_LINE(' REGISTRAR MODULE 2.0 INTEGRATION TEST');
    DBMS_OUTPUT.PUT_LINE('==========================================');


    -- --------------------------------------------------------
    -- SAVE ORIGINAL DATABASE COUNTS
    -- --------------------------------------------------------

    SELECT COUNT(*)
    INTO v_initial_count
    FROM ENROLLMENTS;

    SELECT NVL(MAX(log_id), 0)
    INTO v_initial_log_id
    FROM REGISTRAR_LOG;


    -- --------------------------------------------------------
    -- PREPARE TEST CONDITIONS
    -- --------------------------------------------------------

    UPDATE STUDENTS
    SET status = 'Suspended'
    WHERE student_id = 1049;

    UPDATE COURSES
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('Test conditions prepared.');


    -- --------------------------------------------------------
    -- P1: SUCCESSFUL ENROLLMENT
    -- --------------------------------------------------------

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('P1: ENROLL STUDENT 1010 IN COURSE 103');

    registrar_pkg.enroll_student(
        1010,
        103,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);


    -- Find the newly created enrollment ID.
    SELECT enrollment_id
    INTO v_enrollment_id
    FROM ENROLLMENTS
    WHERE student_id = 1010
      AND course_id = 103
      AND status = reg_constants_pkg.c_status_active;

    DBMS_OUTPUT.PUT_LINE(
        'P1 Enrollment ID: ' || v_enrollment_id
    );


    -- --------------------------------------------------------
    -- P2: DUPLICATE ENROLLMENT
    -- --------------------------------------------------------

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('P2: DUPLICATE ENROLLMENT');

    registrar_pkg.enroll_student(
        1001,
        'CS101',
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);


    -- --------------------------------------------------------
    -- P3: GPA TOO LOW
    -- --------------------------------------------------------

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('P3: GPA TOO LOW');

    registrar_pkg.enroll_student(
        1016,
        'CS501',
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);


    -- --------------------------------------------------------
    -- P4: STUDENT NOT ACTIVE
    -- --------------------------------------------------------

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('P4: SUSPENDED STUDENT');

    registrar_pkg.enroll_student(
        1049,
        104,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);


    -- --------------------------------------------------------
    -- P5: COURSE FULL
    -- --------------------------------------------------------

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('P5: COURSE FULL');

    registrar_pkg.enroll_student(
        1020,
        'ENG101',
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);


    -- --------------------------------------------------------
    -- P6: COURSE NOT FOUND
    -- --------------------------------------------------------

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('P6: COURSE NOT FOUND');

    registrar_pkg.enroll_student(
        1030,
        'XX999',
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);


    -- --------------------------------------------------------
    -- P7: SEATS LEFT
    -- --------------------------------------------------------

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('P7: SEATS LEFT');

    v_seats_id := reg_util_pkg.seats_left(103);

    v_seats_code := reg_util_pkg.seats_left('CS202');

    DBMS_OUTPUT.PUT_LINE(
        'Seats left for course 103: ' || v_seats_id
    );

    DBMS_OUTPUT.PUT_LINE(
        'Seats left for CS202: ' || v_seats_code
    );


    -- --------------------------------------------------------
    -- P8: VALID SCORE
    -- --------------------------------------------------------

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('P8: VALID SCORE');

    registrar_pkg.record_score(
        v_enrollment_id,
        87.3,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);


    -- --------------------------------------------------------
    -- P9: INVALID SCORE
    -- --------------------------------------------------------

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('P9: INVALID SCORE');

    registrar_pkg.record_score(
        5,
        105,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);


    -- --------------------------------------------------------
    -- P10: RECALCULATE GPA
    -- --------------------------------------------------------

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('P10: RECALCULATE GPA');

    registrar_pkg.recalculate_gpa(
        1010,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'Old GPA: ' || TO_CHAR(v_old_gpa, 'FM0.00')
    );

    DBMS_OUTPUT.PUT_LINE(
        'New GPA: ' || TO_CHAR(v_new_gpa, 'FM0.00')
    );


    -- --------------------------------------------------------
    -- P11: TUITION FUNCTIONS
    -- --------------------------------------------------------

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('P11: TUITION CALCULATION');

    v_tuition_1001 :=
        report_pkg.tuition_for_student(1001);

    v_tuition_1010 :=
        report_pkg.tuition_for_student(1010);

    DBMS_OUTPUT.PUT_LINE(
        'Student 1001: ' ||
        reg_util_pkg.format_rwf(v_tuition_1001)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Student 1010: ' ||
        reg_util_pkg.format_rwf(v_tuition_1010)
    );


    -- --------------------------------------------------------
    -- P12: SESSION SUMMARY
    -- --------------------------------------------------------

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('P12: SESSION SUMMARY');

    registrar_pkg.print_session_summary;


    -- --------------------------------------------------------
    -- P13: RESET SESSION
    -- --------------------------------------------------------

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('P13: RESET SESSION');

    registrar_pkg.reset_session;

    registrar_pkg.print_session_summary;


    -- --------------------------------------------------------
    -- P14: PRIVATE ROUTINE VISIBILITY
    -- Run the deliberate compilation-error test separately.
    -- See the separate instructions below.
    -- --------------------------------------------------------

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE(
        'P14: Private routine visibility tested separately.'
    );


    -- --------------------------------------------------------
    -- P15: ROLLBACK
    -- --------------------------------------------------------

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('P15: ROLLBACK');

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('Transaction rolled back.');

    SELECT COUNT(*)
    INTO v_final_count
    FROM ENROLLMENTS;

    DBMS_OUTPUT.PUT_LINE(
        'Original enrollment count: ' || v_initial_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Enrollment count after rollback: ' || v_final_count
    );

    SELECT COUNT(*)
    INTO v_test_log_count
    FROM REGISTRAR_LOG
    WHERE log_id > v_initial_log_id;

    DBMS_OUTPUT.PUT_LINE(
        'Test log rows remaining: ' || v_test_log_count
    );


    IF v_final_count = 75
       AND v_test_log_count = 0 THEN

        DBMS_OUTPUT.PUT_LINE(
            'P15 PASSED: DATABASE RESTORED SUCCESSFULLY.'
        );

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'P15 FAILED: CHECK DATABASE STATE.'
        );

    END IF;


    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE(
        'SESSION SUMMARY AFTER ROLLBACK'
    );

    registrar_pkg.print_session_summary;

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('INTEGRATION TEST FINISHED.');

END;
/
-- ============================================================
-- END OF PHASE 5
-- ============================================================