-- ============================================================================
-- File: 06_integration_test.sql
-- Phase 5.1: Integration Test Script
-- Author: Daddy Muhire | ID: 29637
-- ============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
    v_msg       VARCHAR2(400);
    v_old_gpa   NUMBER;
    v_new_gpa   NUMBER;
    v_enr_id    NUMBER;
    v_seats_id  NUMBER;
    v_seats_cd  NUMBER;
    v_tuition_1 NUMBER;
    v_tuition_2 NUMBER;
BEGIN
    -- Setup test conditions inside the transaction
    UPDATE students
       SET status = 'Suspended'
     WHERE student_id = 1049;

    UPDATE courses
       SET max_capacity = 3
     WHERE course_id = 115;

    -- P1: Valid enrollment by course_id
    registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE('P1: ' || v_msg);

    -- P2: Valid enrollment by course_code
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P2: ' || v_msg);

    -- P3: 500-level course eligibility check (GPA < 3.0 rejected)
    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    DBMS_OUTPUT.PUT_LINE('P3: ' || v_msg);

    -- P4: Non-active student rejected
    registrar_pkg.enroll_student(1049, 104, v_msg);
    DBMS_OUTPUT.PUT_LINE('P4: ' || v_msg);

    -- P5: Full course rejected
    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P5: ' || v_msg);

    -- P6: Unknown course code rejected
    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    DBMS_OUTPUT.PUT_LINE('P6: ' || v_msg);

    -- P7: Overloaded seats_left by course_id and course_code
    v_seats_id := reg_util_pkg.seats_left(103);
    v_seats_cd := reg_util_pkg.seats_left('CS202');
    DBMS_OUTPUT.PUT_LINE('P7: seats_left(103)=' || v_seats_id || ', seats_left(CS202)=' || v_seats_cd);

    -- P8: Valid score recording with 0.5 rounding and grade assignment
    SELECT enrollment_id
      INTO v_enr_id
      FROM enrollments
     WHERE student_id = 1010
       AND course_id  = 103;

    registrar_pkg.record_score(v_enr_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('P8: ' || v_msg);

    -- P9: Out-of-range score rejected
    registrar_pkg.record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('P9: ' || v_msg);

    -- P10: GPA recalculation and logging
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('P10: ' || TO_CHAR(v_old_gpa, 'FM0.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

    -- P11: Tuition lookup and RWF formatting via report_pkg and reg_util_pkg
    v_tuition_1 := report_pkg.tuition_for_student(1001);
    v_tuition_2 := report_pkg.tuition_for_student(1010);
    DBMS_OUTPUT.PUT_LINE('P11: 1001=' || reg_util_pkg.format_rwf(v_tuition_1)
        || ', 1010=' || reg_util_pkg.format_rwf(v_tuition_2));

    -- P12: Session summary before reset
    DBMS_OUTPUT.PUT_LINE('--- P12 Summary ---');
    registrar_pkg.print_session_summary;

    -- P13: Reset session counters and print summary again
    DBMS_OUTPUT.PUT_LINE('--- P13 Reset & Summary ---');
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;

    -- P14: Private helper encapsulation check (uncommenting should raise PLS-00302)
    -- v_msg := registrar_pkg.can_enroll(1010, 103);
END;
/

ROLLBACK;

SELECT COUNT(*) AS enrollments_count FROM enrollments;
SELECT COUNT(*) AS registrar_log_count FROM registrar_log;