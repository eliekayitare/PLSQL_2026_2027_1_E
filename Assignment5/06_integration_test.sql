-- =========================================================
-- ASSIGNMENT 5 - PHASE 5
-- FILE: 06_integration_test.sql
-- PURPOSE: Integration tests for registrar and report packages
-- =========================================================

SET SERVEROUTPUT ON;

-- Save the original log count for rollback verification.
VARIABLE initial_log_count NUMBER;
VARIABLE p1_enrollment_id NUMBER;

BEGIN
    SELECT COUNT(*)
    INTO :initial_log_count
    FROM registrar_log;
END;
/

-- =========================================================
-- PREPARE TEST CONDITIONS
-- These changes belong to the same transaction as the tests.
-- =========================================================

UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

-- =========================================================
-- P1: Successful enrollment
-- =========================================================

DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(1010, 103, v_message);
    DBMS_OUTPUT.PUT_LINE('P1: ' || v_message);
END;
/

-- Find the enrollment created in P1.
BEGIN
    SELECT MAX(enrollment_id)
    INTO :p1_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;
END;
/

-- =========================================================
-- P2: Duplicate enrollment
-- =========================================================

DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(1001, 'CS101', v_message);
    DBMS_OUTPUT.PUT_LINE('P2: ' || v_message);
END;
/

-- =========================================================
-- P3: GPA too low for a 500-level course
-- =========================================================

DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(1016, 'CS501', v_message);
    DBMS_OUTPUT.PUT_LINE('P3: ' || v_message);
END;
/

-- =========================================================
-- P4: Student is suspended
-- =========================================================

DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(1049, 104, v_message);
    DBMS_OUTPUT.PUT_LINE('P4: ' || v_message);
END;
/

-- =========================================================
-- P5: Course is full
-- =========================================================

DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(1020, 'ENG101', v_message);
    DBMS_OUTPUT.PUT_LINE('P5: ' || v_message);
END;
/

-- =========================================================
-- P6: Course does not exist
-- =========================================================

DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(1030, 'XX999', v_message);
    DBMS_OUTPUT.PUT_LINE('P6: ' || v_message);
END;
/

-- =========================================================
-- P7: Seats left using both overloaded functions
-- =========================================================

SELECT reg_util_pkg.seats_left(103) AS seats_by_id,
       reg_util_pkg.seats_left('CS202') AS seats_by_code
FROM dual;

-- =========================================================
-- P8: Record a valid score for the P1 enrollment
-- =========================================================

DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.record_score(
        :p1_enrollment_id,
        87.3,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P8: ' || v_message);
END;
/

-- =========================================================
-- P9: Reject an invalid score
-- =========================================================

SELECT score AS score_before_p9
FROM enrollments
WHERE enrollment_id = 5;

DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE('P9: ' || v_message);
END;
/

SELECT score AS score_after_p9
FROM enrollments
WHERE enrollment_id = 5;

-- =========================================================
-- P10: Recalculate GPA
-- =========================================================

DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    registrar_pkg.recalculate_gpa(
        1010,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'P10: GPA changed from ' ||
        TO_CHAR(v_old_gpa, 'FM990D00') ||
        ' to ' ||
        TO_CHAR(v_new_gpa, 'FM990D00')
    );
END;
/

-- =========================================================
-- P11: Tuition calculations
-- =========================================================

SELECT report_pkg.tuition_for_student(1001) AS alice_tuition,
       report_pkg.tuition_for_student(1010) AS jack_tuition
FROM dual;

-- =========================================================
-- P12: Print session summary
-- =========================================================

BEGIN
    registrar_pkg.print_session_summary;
END;
/

-- =========================================================
-- P14: PRIVATE ROUTINE ACCESS TEST
-- Run this separately in SQL Developer.
-- Expected error: PLS-00302
--
-- BEGIN
--     DBMS_OUTPUT.PUT_LINE(registrar_pkg.can_enroll(1010, 103));
-- END;
-- /
-- =========================================================

-- =========================================================
-- ROLLBACK THE ENTIRE TEST TRANSACTION
-- =========================================================

ROLLBACK;

-- =========================================================
-- P15: Verify rollback
-- =========================================================

SELECT COUNT(*) AS enrollment_count_after_rollback
FROM enrollments;

SELECT COUNT(*) AS log_count_after_rollback,
       :initial_log_count AS original_log_count
FROM registrar_log;

-- =========================================================
-- README QUESTION 3:
-- Check package counters AFTER rollback, BEFORE reset.
-- Package variables are not transactional.
-- =========================================================

BEGIN
    registrar_pkg.print_session_summary;
END;
/

-- =========================================================
-- P13: Reset session counters and verify they are zero
-- =========================================================

BEGIN
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
END;
/

-- =========================================================
-- END OF INTEGRATION TEST
-- =========================================================
