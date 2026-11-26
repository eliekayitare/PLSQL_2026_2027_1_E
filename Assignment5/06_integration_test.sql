
-- =====================================================
-- ASSIGNMENT 5: PHASE 5
-- File: 06_integration_test.sql
-- Purpose: Integration Testing
-- Author: MANZI KEVIN | ID: 28242
-- =====================================================

SET SERVEROUTPUT ON;

-- =====================================================
-- 5.1 PREPARE TEST CONDITIONS
-- =====================================================

-- Record the original number of log records
-- so that rollback can be verified accurately.

VARIABLE v_log_before NUMBER;

BEGIN
    SELECT COUNT(*)
    INTO :v_log_before
    FROM REGISTRAR_LOG;
END;
/

-- Suspend student 1049
UPDATE STUDENTS
SET STATUS = 'Suspended'
WHERE STUDENT_ID = 1049;

-- Set course 115 maximum students to 3
UPDATE COURSES
SET MAX_STUDENTS = 3
WHERE COURSE_ID = 115;

-- Verify student status
SELECT STUDENT_ID, FIRST_NAME, LAST_NAME, STATUS
FROM STUDENTS
WHERE STUDENT_ID = 1049;

-- Verify course capacity
SELECT COURSE_ID, COURSE_CODE, MAX_STUDENTS
FROM COURSES
WHERE COURSE_ID = 115;


-- =====================================================
-- P1: SUCCESSFUL ENROLLMENT
-- =====================================================

DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.enroll_student(
        1010,
        103,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P1 RESULT: ' || v_message);
END;
/


-- =====================================================
-- P2: REJECT ALREADY ENROLLED STUDENT
-- =====================================================

DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.enroll_student(
        1001,
        'CS101',
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P2 RESULT: ' || v_message);
END;
/


-- =====================================================
-- P3: REJECT LOW GPA
-- =====================================================

DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.enroll_student(
        1016,
        'CS501',
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P3 RESULT: ' || v_message);
END;
/


-- =====================================================
-- P4: REJECT INACTIVE STUDENT
-- =====================================================

DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.enroll_student(
        1049,
        104,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P4 RESULT: ' || v_message);
END;
/


-- =====================================================
-- P5: REJECT ENROLLMENT WHEN COURSE IS FULL
-- =====================================================

DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.enroll_student(
        1020,
        'ENG101',
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P5 RESULT: ' || v_message);
END;
/


-- =====================================================
-- P6: REJECT UNKNOWN COURSE
-- =====================================================

DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.enroll_student(
        1030,
        'XX999',
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P6 RESULT: ' || v_message);
END;
/


-- =====================================================
-- P7: CHECK AVAILABLE COURSE SEATS
-- USING BOTH OVERLOADED FUNCTIONS
-- =====================================================

BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'P7 ID VERSION: ' ||
        reg_util_pkg.seats_left(103)
    );

    DBMS_OUTPUT.PUT_LINE(
        'P7 CODE VERSION: ' ||
        reg_util_pkg.seats_left('CS202')
    );
END;
/


-- =====================================================
-- P8: RECORD STUDENT SCORE
-- Use the enrollment created in P1
-- =====================================================

DECLARE
    v_enrollment_id ENROLLMENTS.ENROLLMENT_ID%TYPE;
    v_message       VARCHAR2(4000);
BEGIN
    SELECT ENROLLMENT_ID
    INTO v_enrollment_id
    FROM ENROLLMENTS
    WHERE STUDENT_ID = 1010
      AND COURSE_ID = 103;

    registrar_pkg.record_score(
        v_enrollment_id,
        87.3,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P8 RESULT: ' || v_message);
END;
/


-- =====================================================
-- P9: REJECT INVALID SCORE
-- =====================================================

DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.record_score(
        5,
        105,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P9 RESULT: ' || v_message);
END;
/


-- =====================================================
-- P10: RECALCULATE STUDENT GPA
-- =====================================================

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
        'P10 RESULT: ' || v_old_gpa || ' -> ' || v_new_gpa
    );
END;
/

-- =====================================================
-- P11: TEST TUITION REPORT
-- Test both students within the integration transaction.
-- P1 enrollment for student 1010 must still exist.
-- =====================================================

DECLARE
    v_tuition_1001 NUMBER;
    v_tuition_1010 NUMBER;
BEGIN
    v_tuition_1001 := report_pkg.tuition_for_student(1001);
    v_tuition_1010 := report_pkg.tuition_for_student(1010);

    DBMS_OUTPUT.PUT_LINE('P11: TUITION REPORT');

    DBMS_OUTPUT.PUT_LINE(
        'Student 1001 Tuition: RWF ' ||
        TO_CHAR(v_tuition_1001, 'FM999,999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Student 1010 Tuition: RWF ' ||
        TO_CHAR(v_tuition_1010, 'FM999,999,999')
    );
END;
/

-- =====================================================
-- P12: PRINT SESSION SUMMARY
-- =====================================================

BEGIN
    DBMS_OUTPUT.PUT_LINE('P12: REGISTRATION SESSION SUMMARY');

    registrar_pkg.print_session_summary;
END;
/


-- =====================================================
-- P14: TEST PRIVATE PACKAGE ACCESS
-- This call is expected to produce a compilation error
-- because CAN_ENROLL is private to REGISTRAR_PKG.
-- =====================================================

DECLARE
    v_result VARCHAR2(4000);
BEGIN
    v_result := registrar_pkg.can_enroll(1010, 103);

    DBMS_OUTPUT.PUT_LINE('P14 RESULT: ' || v_result);
END;
/

-- =====================================================
-- P15: ROLLBACK TRANSACTION AND VERIFY

ROLLBACK;

DECLARE
    v_enrollments       NUMBER;
    v_log_rows          NUMBER;
    v_p1_enrollment     NUMBER;
BEGIN
    -- Check total enrollment records
    SELECT COUNT(*)
    INTO v_enrollments
    FROM enrollments;

    -- Check total registrar log records
    SELECT COUNT(*)
    INTO v_log_rows
    FROM registrar_log;

    -- Confirm the P1 enrollment was removed
    SELECT COUNT(*)
    INTO v_p1_enrollment
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;

    DBMS_OUTPUT.PUT_LINE('P15: ROLLBACK VERIFICATION');
    DBMS_OUTPUT.PUT_LINE('--------------------------------');

    DBMS_OUTPUT.PUT_LINE(
        'Enrollments remaining: ' || v_enrollments
    );

    DBMS_OUTPUT.PUT_LINE(
        'Registrar log rows remaining: ' || v_log_rows
    );

    DBMS_OUTPUT.PUT_LINE(
        'P1 enrollment records remaining: ' || v_p1_enrollment
    );

    IF v_enrollments = 75
       AND v_log_rows = :v_log_before
       AND v_p1_enrollment = 0
    THEN
        DBMS_OUTPUT.PUT_LINE(
            'P15 RESULT: SUCCESS - Rollback restored the database.'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'P15 RESULT: CHECK REQUIRED.'
        );
    END IF;
END;
/
-- P16: SESSION SUMMARY AFTER ROLLBACK
-- Verify that package counters are not rolled back.

BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'P16: SESSION SUMMARY AFTER ROLLBACK'
    );

    registrar_pkg.print_session_summary;
END;
/
-- P13: RESET SESSION AND VERIFY COUNTERS
-- Run AFTER the post-rollback session summary.

BEGIN
    DBMS_OUTPUT.PUT_LINE('P13: RESET REGISTRATION SESSION');

    registrar_pkg.reset_session;

    DBMS_OUTPUT.PUT_LINE('P13: SESSION SUMMARY AFTER RESET');

    registrar_pkg.print_session_summary;
END;
/

