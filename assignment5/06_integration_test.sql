-- ============================================================================
-- SCRIPT : Integration_test
-- Purpose: Integration testing for Registrar Module 2.0 (P1 - P15)
-- Author : BYIRINGIRO FRED |ID: 20251IMA024
-- ============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED;

--Phase 5.1 - Integration testing for Registrar Module 2.0 (P1 - P15)---

DECLARE
    v_msg VARCHAR2(400);
    v_p1_enroll_id  ENROLLMENTS.enrollment_id%TYPE;
    v_old_gpa STUDENTS.gpa%TYPE;
    v_new_gpa STUDENTS.gpa%TYPE;
    v_seats_id NUMBER;
    v_seats_code NUMBER;
    v_tuition_1001 NUMBER;
    v_tuition_1010 NUMBER;
    v_log_count_pre NUMBER;
BEGIN
    -- Record initial log count before test starts to verify rollback later
    SELECT COUNT(*) INTO v_log_count_pre FROM REGISTRAR_LOG;

    -- Reset session counters so we start cleanly from 0
    registrar_pkg.reset_session;

    -- ------------------------------------------------------------------------
    -- 1. Prepare Test Conditions (within the same transaction)
    -- ------------------------------------------------------------------------
    UPDATE STUDENTS
       SET status = 'Suspended'
     WHERE student_id = 1049;

    UPDATE COURSES
       SET max_students = 3
     WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('--- STARTING INTEGRATION TESTS (P1 - P14) ---');

    -- P1: Enroll student 1010 in course 103 (Valid enrollment)
  
  registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE('P1  | ' || v_msg);

    -- Dynamically fetch the enrollment_id just created in P1 for use in P8
    SELECT enrollment_id
      INTO v_p1_enroll_id
      FROM ENROLLMENTS
     WHERE student_id = 1010
       AND course_id = 103
       AND status = reg_constants_pkg.c_status_active;

    -- P2: Enroll student 1001 in 'CS101' (Already enrolled)

    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P2  | ' || v_msg);

    -- P3: Enroll student 1016 in 'CS501' (500-level course, GPA < 3.0)

    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    DBMS_OUTPUT.PUT_LINE('P3  | ' || v_msg);

    -- P4: Enroll student 1049 in course 104 (Student status is Suspended)

    registrar_pkg.enroll_student(1049, 104, v_msg);
    DBMS_OUTPUT.PUT_LINE('P4  | ' || v_msg);

    -- P5: Enroll student 1020 in 'ENG101' (Course full)

    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P5  | ' || v_msg);

    -- P6: Enroll student 1030 in 'XX999' (Course code does not exist)

    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    DBMS_OUTPUT.PUT_LINE('P6  | ' || v_msg);

    -- P7: Check overloaded seats_left functions for course 103 / 'CS202'

    v_seats_id   := reg_util_pkg.seats_left(103);
    v_seats_code := reg_util_pkg.seats_left('CS202');
    DBMS_OUTPUT.PUT_LINE('P7  | seats_left(103) = ' || v_seats_id || 
                         ', seats_left(''CS202'') = ' || v_seats_code);

    -- P8: Record valid score 87.3 on P1 enrollment (rounds to 87.5 -> B)

    registrar_pkg.record_score(v_p1_enroll_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('P8  | ' || v_msg);

    -- P9: Record invalid out-of-range score 105 on enrollment_id 5

    registrar_pkg.record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('P9  | ' || v_msg);

    -- P10: Recalculate GPA for student 1010

    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('P10 | GPA updated: ' || TO_CHAR(v_old_gpa, '0.00') || 
                         ' -> ' || TO_CHAR(v_new_gpa, '0.00'));

    -- P11: Check tuition calculation for students 1001 and 1010

    v_tuition_1001 := report_pkg.tuition_for_student(1001);
    v_tuition_1010 := report_pkg.tuition_for_student(1010);
    DBMS_OUTPUT.PUT_LINE('P11 | Student 1001: ' || reg_util_pkg.format_rwf(v_tuition_1001) ||
                         ' | Student 1010: ' || reg_util_pkg.format_rwf(v_tuition_1010));

    -- P12: Print session summary before reset

    DBMS_OUTPUT.PUT_LINE('--- P12: Session Summary Before Reset ---');
    registrar_pkg.print_session_summary;

    -- P13: Reset session counters and print again

    DBMS_OUTPUT.PUT_LINE('--- P13: Session Summary After Reset ---');
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;

    -- P14: Private routine visibility test

    -- NOTE: Uncomment the line below to capture the PLS-00302 screenshot, then re-comment it!
    -- v_msg := registrar_pkg.can_enroll(1010, 103);

END;
/

-- ============================================================================
-- P15: Rollback transaction and prove database state is untouched
-- ============================================================================

ROLLBACK;

BEGIN
    DBMS_OUTPUT.PUT_LINE('--- P15: Verification After ROLLBACK ---');
END;
/

SELECT COUNT(*) AS total_enrollments 
  FROM ENROLLMENTS;

SELECT COUNT(*) AS test_logs_remaining 
  FROM REGISTRAR_LOG 
 WHERE TRUNC(logged_at) = TRUNC(SYSDATE) 
   AND (details LIKE '%1010%' OR details LIKE '%XX999%');

-- ============================================================================
-- README Question 3 Verification: Run summary AFTER Rollback (before reset)
-- ============================================================================
BEGIN
    DBMS_OUTPUT.PUT_LINE('-- Session Summary After ROLLBACK --');
    registrar_pkg.print_session_summary;
END;
/