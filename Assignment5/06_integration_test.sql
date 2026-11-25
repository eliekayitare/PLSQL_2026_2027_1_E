
-- ============================================================
-- AUCA - INSY 8311
-- ASSIGNMENT 5 - PHASE 5.1
-- FILE: 06_integration_test.sql
--
-- Purpose:
-- Integration testing of REGISTRAR_PKG, REG_UTIL_PKG
-- and REPORT_PKG in one transaction.
--
-- Student: Emerance Himbazwe
-- Student ID: 28769
--
-- IMPORTANT:
-- Do not COMMIT this transaction.
-- P14 is tested separately.
-- The final ROLLBACK restores the original database data.
-- ============================================================

SET SERVEROUTPUT ON;
SET AUTOCOMMIT OFF;

-- ============================================================
-- P1-P13: INTEGRATION TEST
-- ============================================================

DECLARE
    v_message          VARCHAR2(4000);
    v_p1_enrollment_id NUMBER;
    v_old_gpa          NUMBER;
    v_new_gpa          NUMBER;
    v_score_before     NUMBER;
    v_score_after      NUMBER;
    v_seats_by_id      NUMBER;
    v_seats_by_code    NUMBER;
    v_tuition_1001     NUMBER;
    v_tuition_1010     NUMBER;
BEGIN
    -- Reset package-session counters before testing.
    registrar_pkg.reset_session;

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('PHASE 5.1 - INTEGRATION TEST');
    DBMS_OUTPUT.PUT_LINE('========================================');

    -- --------------------------------------------------------
    -- PREPARE TEST CONDITIONS
    -- --------------------------------------------------------

    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('Test conditions prepared.');
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');

    -- --------------------------------------------------------
    -- P1: Enroll student 1010 in course 103.
    -- Expected: Enrolled.
    -- --------------------------------------------------------

    registrar_pkg.enroll_student(
        p_student_id => 1010,
        p_course_id  => 103,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P1: ' || v_message);

    -- Find the enrollment ID created by P1 using SQL.
    SELECT MAX(enrollment_id)
    INTO v_p1_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;

    DBMS_OUTPUT.PUT_LINE(
        'P1 enrollment ID: ' || v_p1_enrollment_id
    );

    -- --------------------------------------------------------
    -- P2: Enroll student 1001 in CS101 again.
    -- Expected: Rejected: ALREADY ENROLLED.
    -- --------------------------------------------------------

    registrar_pkg.enroll_student(
        p_student_id  => 1001,
        p_course_code => 'CS101',
        p_message     => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P2: ' || v_message);

    -- --------------------------------------------------------
    -- P3: Enroll student 1016 in CS501.
    -- Expected: Rejected: GPA TOO LOW.
    -- --------------------------------------------------------

    registrar_pkg.enroll_student(
        p_student_id  => 1016,
        p_course_code => 'CS501',
        p_message     => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P3: ' || v_message);

    -- --------------------------------------------------------
    -- P4: Enroll suspended student 1049 in course 104.
    -- Expected: Rejected: STUDENT NOT ACTIVE.
    -- --------------------------------------------------------

    registrar_pkg.enroll_student(
        p_student_id => 1049,
        p_course_id  => 104,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P4: ' || v_message);

    -- --------------------------------------------------------
    -- P5: Enroll student 1020 in ENG101.
    -- Expected: Rejected: COURSE FULL.
    -- --------------------------------------------------------

    registrar_pkg.enroll_student(
        p_student_id  => 1020,
        p_course_code => 'ENG101',
        p_message     => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P5: ' || v_message);

    -- --------------------------------------------------------
    -- P6: Enroll student 1030 in nonexistent course XX999.
    -- Expected: Rejected: COURSE NOT FOUND.
    -- --------------------------------------------------------

    registrar_pkg.enroll_student(
        p_student_id  => 1030,
        p_course_code => 'XX999',
        p_message     => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P6: ' || v_message);

    -- --------------------------------------------------------
    -- P7: Check seats using course ID and course code.
    -- Expected: Both return 14.
    -- --------------------------------------------------------

    v_seats_by_id := reg_util_pkg.seats_left(103);

    v_seats_by_code := reg_util_pkg.seats_left('CS202');

    DBMS_OUTPUT.PUT_LINE(
        'P7 seats_left(103): ' || v_seats_by_id
    );

    DBMS_OUTPUT.PUT_LINE(
        'P7 seats_left(CS202): ' || v_seats_by_code
    );

    -- --------------------------------------------------------
    -- P8: Record score 87.3 for the enrollment created in P1.
    -- Expected: Score saved: 87.5 (B).
    -- --------------------------------------------------------

    registrar_pkg.record_score(
        p_enrollment_id => v_p1_enrollment_id,
        p_score         => 87.3,
        p_message       => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P8: ' || v_message);

    -- --------------------------------------------------------
    -- P9: Record invalid score 105 for enrollment 5.
    -- Expected: Rejected; score unchanged.
    -- --------------------------------------------------------

    SELECT score
    INTO v_score_before
    FROM enrollments
    WHERE enrollment_id = 5;

    registrar_pkg.record_score(
        p_enrollment_id => 5,
        p_score         => 105,
        p_message       => v_message
    );

    SELECT score
    INTO v_score_after
    FROM enrollments
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE('P9: ' || v_message);

    DBMS_OUTPUT.PUT_LINE(
        'Score before: ' ||
        NVL(TO_CHAR(v_score_before), 'NULL')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Score after: ' ||
        NVL(TO_CHAR(v_score_after), 'NULL')
    );

    -- --------------------------------------------------------
    -- P10: Recalculate GPA for student 1010.
    -- Expected: 2.80 -> 3.05.
    -- --------------------------------------------------------

    registrar_pkg.recalculate_gpa(
        p_student_id => 1010,
        p_old_gpa     => v_old_gpa,
        p_new_gpa     => v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'P10 old GPA: ' ||
        NVL(TO_CHAR(v_old_gpa), 'NULL')
    );

    DBMS_OUTPUT.PUT_LINE(
        'P10 new GPA: ' ||
        NVL(TO_CHAR(v_new_gpa), 'NULL')
    );

    -- --------------------------------------------------------
    -- P11: Calculate tuition for students 1001 and 1010.
    -- Expected: RWF 2,100,000 and RWF 1,500,000.
    -- --------------------------------------------------------

    v_tuition_1001 :=
        report_pkg.tuition_for_student(1001);

    v_tuition_1010 :=
        report_pkg.tuition_for_student(1010);

    DBMS_OUTPUT.PUT_LINE(
        'P11 student 1001 tuition: ' ||
        reg_util_pkg.format_rwf(v_tuition_1001)
    );

    DBMS_OUTPUT.PUT_LINE(
        'P11 student 1010 tuition: ' ||
        reg_util_pkg.format_rwf(v_tuition_1010)
    );

    -- --------------------------------------------------------
    -- P12: Print session summary.
    -- --------------------------------------------------------

    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('P12 SESSION SUMMARY');

    registrar_pkg.print_session_summary;

    -- --------------------------------------------------------
    -- P13: Reset session and print summary again.
    -- Expected: All counters 0.
    -- --------------------------------------------------------

    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('P13 RESET SESSION');

    registrar_pkg.reset_session;

    registrar_pkg.print_session_summary;

    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('P1-P13 TESTS COMPLETED.');

    DBMS_OUTPUT.PUT_LINE(
        'The transaction has NOT been committed.'
    );
END;
/

-- ============================================================
-- P14: TEST ACCESS TO PRIVATE CAN_ENROLL FUNCTION
--
-- Run this separately before executing ROLLBACK.
-- Expected compilation error: PLS-00302.
--
-- Take a screenshot of the error.
-- Leave the call commented out in the final script.
-- ============================================================

-- BEGIN
--     DBMS_OUTPUT.PUT_LINE(
--         registrar_pkg.can_enroll(1010, 103)
--     );
-- END;
-- /

-- ============================================================
-- P15: ROLLBACK AND VERIFY DATABASE RESTORATION
-- ============================================================

ROLLBACK;

-- Verify that the original 75 enrollment rows remain.
SELECT COUNT(*) AS TOTAL_ENROLLMENTS_AFTER_ROLLBACK
FROM enrollments;

-- Verify that no test log rows remain.
SELECT COUNT(*) AS LOG_ROWS_AFTER_ROLLBACK
FROM registrar_log;

-- Verify student 1049's original status.
SELECT
    student_id,
    status
FROM students
WHERE student_id = 1049;

-- Verify course 115's original capacity.
SELECT
    course_id,
    course_code,
    max_students
FROM courses
WHERE course_id = 115;

-- ============================================================
-- README QUESTION 3:
-- Print the session summary after ROLLBACK.
-- Do not reset the counters before this call.
-- ============================================================

BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'SESSION SUMMARY AFTER ROLLBACK'
    );

    registrar_pkg.print_session_summary;
END;
/

-- ============================================================
-- END OF PHASE 5.1
-- ============================================================
