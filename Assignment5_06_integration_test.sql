-- ============================================================================
-- Script  : 06_integration_test.sql
-- Phase   : Phase 5.1 - Integration Test (Tests P1 - P15)
-- Purpose : Prepares temporary test conditions in a single transaction,
--           verifies all four packages against rules R1-R10, tests private
--           encapsulation (P14), rolls back all DML, and verifies clean state.
-- Author  : [Charles IRADUKUNDA] | ID: [20252SEN115]
-- ============================================================================

SET SERVEROUTPUT ON;

-- ----------------------------------------------------------------------------
-- Baseline check before transaction starts
-- ----------------------------------------------------------------------------
PROMPT === PRE-TEST COUNTS ===
SELECT COUNT(*) AS enrollments_before FROM enrollments;
SELECT COUNT(*) AS log_rows_before    FROM registrar_log;

-- ----------------------------------------------------------------------------
-- Prepare temporary test conditions (no COMMIT - single transaction)
-- ----------------------------------------------------------------------------
UPDATE students
   SET status = 'Suspended'
 WHERE student_id = 1049;

UPDATE courses
   SET max_students = 3
 WHERE course_id = 115;

-- ----------------------------------------------------------------------------
-- Run Tests P1 through P13
-- ----------------------------------------------------------------------------
DECLARE
    v_msg         VARCHAR2(400);
    v_p1_enroll   enrollments.enrollment_id%TYPE;
    v_old_gpa     NUMBER;
    v_new_gpa     NUMBER;
    v_seats_id    NUMBER;
    v_seats_code  NUMBER;
    v_tuition_1   NUMBER;
    v_tuition_2   NUMBER;
BEGIN
    -- Reset counters in case registrar_pkg was already used earlier in this session
    registrar_pkg.reset_session;

    -- P1: Valid enrollment by ID
    registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE('P1  : ' || v_msg);

    -- Dynamically find the enrollment_id created in P1 for Test P8
    SELECT MAX(enrollment_id)
      INTO v_p1_enroll
      FROM enrollments
     WHERE student_id = 1010
       AND course_id  = 103;

    -- P2: Duplicate enrollment by course code
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P2  : ' || v_msg);

    -- P3: 500-level course with GPA < 3.0
    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    DBMS_OUTPUT.PUT_LINE('P3  : ' || v_msg);

    -- P4: Suspended student
    registrar_pkg.enroll_student(1049, 104, v_msg);
    DBMS_OUTPUT.PUT_LINE('P4  : ' || v_msg);

    -- P5: Full course
    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P5  : ' || v_msg);

    -- P6: Non-existent course code
    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    DBMS_OUTPUT.PUT_LINE('P6  : ' || v_msg);

    -- P7: Overloaded seats_left by ID and by code
    v_seats_id   := reg_util_pkg.seats_left(103);
    v_seats_code := reg_util_pkg.seats_left('CS202');
    DBMS_OUTPUT.PUT_LINE('P7  : seats_left(103) = ' || v_seats_id ||
                         ', seats_left(''CS202'') = ' || v_seats_code);

    -- P8: Valid score rounded to nearest 0.5
    registrar_pkg.record_score(v_p1_enroll, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('P8  : ' || v_msg);

    -- P9: Out-of-range score rejected
    registrar_pkg.record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('P9  : ' || v_msg);

    -- P10: Recalculate GPA for student 1010
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('P10 : GPA ' || TO_CHAR(v_old_gpa, 'FM0.00') ||
                         ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

    -- P11: Tuition calculations for students 1001 and 1010
    v_tuition_1 := report_pkg.tuition_for_student(1001);
    v_tuition_2 := report_pkg.tuition_for_student(1010);
    DBMS_OUTPUT.PUT_LINE('P11 : 1001 = ' || reg_util_pkg.format_rwf(v_tuition_1) ||
                         ', 1010 = ' || reg_util_pkg.format_rwf(v_tuition_2));

    -- P12: Print session summary before reset
    DBMS_OUTPUT.PUT_LINE('P12 : Session summary before reset:');
    registrar_pkg.print_session_summary;

    -- P13: Reset session and print summary again
    registrar_pkg.reset_session;
    DBMS_OUTPUT.PUT_LINE('P13 : Session summary after reset:');
    registrar_pkg.print_session_summary;
END;
/

-- ----------------------------------------------------------------------------
-- P14: Encapsulation check (run once uncommented to capture PLS-00302
--      screenshot for your PDF report, then keep commented out so script runs)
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
-- P15: Rollback all test DML and verify database state
-- ----------------------------------------------------------------------------
ROLLBACK;

PROMPT === P15: POST-ROLLBACK VERIFICATION ===
SELECT COUNT(*) AS enrollments_after FROM enrollments;
SELECT COUNT(*) AS log_rows_after    FROM registrar_log;

-- ----------------------------------------------------------------------------
-- README Question 3 observation:
-- Run an action, check summary, ROLLBACK, and check summary again
-- ----------------------------------------------------------------------------
PROMPT === README Q3 OBSERVATION: SESSION STATE ACROSS ROLLBACK ===
DECLARE
    v_msg VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    DBMS_OUTPUT.PUT_LINE('Before ROLLBACK:');
    registrar_pkg.print_session_summary;
END;
/

ROLLBACK;

BEGIN
    DBMS_OUTPUT.PUT_LINE('After ROLLBACK:');
    registrar_pkg.print_session_summary;
    registrar_pkg.reset_session;
END;
/
