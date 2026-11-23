-- =====================================================
-- ASSIGNMENT 5: PHASE 5
-- File: 06_integration_test.sql
-- Purpose: Integration Testing
-- Author: MANZI KEVIN | ID: 28242
-- =====================================================

SET SERVEROUTPUT ON;

-- 5.1 Prepare Test Conditions

-- Start transaction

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
-- P1: Successful Enrollment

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
-- P2: Reject Already Enrolled Student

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
-- P3: Reject Low GPA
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
-- P4: Reject Inactive Student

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
-- P5: Reject Enrollment When Course Is Full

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
-- P6: Reject Unknown Course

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
-- P7: Check Available Course Seats

BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'P7 RESULT: ' ||
        reg_util_pkg.seats_left('CS202')
    );
END;
/

-- P8: Record Student Score

DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.record_score(
        101,
        87.3,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P8 RESULT: ' || v_message);
END;
/

-- P9: Reject Invalid Score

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

-- P10: Recalculate Student GPA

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
-- P11: Student Transcript Reports

BEGIN
    DBMS_OUTPUT.PUT_LINE('P11: STUDENT 1001');
    report_pkg.student_transcript(1001);

    DBMS_OUTPUT.PUT_LINE('P11: STUDENT 1010');
    report_pkg.student_transcript(1010);
END;
/
-- P12: Print Session Summary

BEGIN
    DBMS_OUTPUT.PUT_LINE('P12: REGISTRATION SESSION SUMMARY');

    registrar_pkg.print_session_summary;
END;
/
-- P13: Reset Session and Print Summary

BEGIN
    DBMS_OUTPUT.PUT_LINE('P13: RESET REGISTRATION SESSION');

    registrar_pkg.reset_session;

    DBMS_OUTPUT.PUT_LINE('P13: SESSION SUMMARY AFTER RESET');

    registrar_pkg.print_session_summary;
END;
/
-- P14: Test Private Package Access
DECLARE
    v_result VARCHAR2(4000);
BEGIN
    v_result := registrar_pkg.can_enroll(1010, 103);

    DBMS_OUTPUT.PUT_LINE('P14 RESULT: ' || v_result);
END;
/

-- P15: Rollback Transaction and Verify
ROLLBACK;

DECLARE
    v_enrollments NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_enrollments
    FROM ENROLLMENTS;

    DBMS_OUTPUT.PUT_LINE('P15: ROLLBACK VERIFICATION');
    DBMS_OUTPUT.PUT_LINE(
        'Enrollments remaining: ' || v_enrollments
    );

    IF v_enrollments = 75 THEN
        DBMS_OUTPUT.PUT_LINE(
            'P15 RESULT: SUCCESS - Enrollment count restored.'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'P15 RESULT: CHECK REQUIRED.'
        );
    END IF;
END;
/
