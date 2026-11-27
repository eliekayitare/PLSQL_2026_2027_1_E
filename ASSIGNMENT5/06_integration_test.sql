-- =====================================================
-- ASSIGNMENT 5: REGISTRAR MODULE 2.0
-- PHASE 5: INTEGRATION TESTING
-- Purpose: Test the registrar package using different
-- student and course scenarios in one transaction.
--Name:[UMUTONIWASE Sonia]
--ID:[20251IMA013]
-- =====================================================

PHASE 5: INTEGRATION TESTING
CODE:

SELECT COUNT(*) AS TOTAL_ENROLLMENTS
FROM ENROLLMENTS;
--This query checks the current number of enrollment records before integration testing. It helps us confirm whether the database still matches the original baseline.

SET SERVEROUTPUT ON;

-- Prepare integration test conditions
UPDATE STUDENTS
SET STATUS = 'Suspended'
WHERE STUDENT_ID = 1049;

UPDATE COURSES
SET MAX_STUDENTS = 3
WHERE COURSE_ID = 115;

-- P1: Enroll student 1010 in course 103
CODE:

DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(1010, 103, v_message);
    DBMS_OUTPUT.PUT_LINE('P1: ' || v_message);
END;
/
--This test prepares the required conditions and checks whether an active student can successfully enroll in a course.

--P2 – Test duplicate enrollment
CODE:

 DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(1001, 'CS101', v_message);
    DBMS_OUTPUT.PUT_LINE('P2: ' || v_message);
END;
/
--This test checks whether the system prevents a student from enrolling in the same course twice. 

--P3: Testing GPA restriction
CODE:

DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(1016, 'CS501', v_message);
    DBMS_OUTPUT.PUT_LINE('P3: ' || v_message);
END;
/
--This test checks whether a student with GPA below 3.0 is prevented from enrolling in CS501.

--P4: Testing inactive student restriction
CODE:

DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(1049, 104, v_message);
    DBMS_OUTPUT.PUT_LINE('P4: ' || v_message);
END;
/
--This test checks whether a suspended student is prevented from enrolling in a course.

--P5: Testing full course restriction
CODE:

DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(1020, 'ENG101', v_message);
    DBMS_OUTPUT.PUT_LINE('P5: ' || v_message);
END;
/
--This test checks whether the system prevents enrollment when a course has reached its maximum capacity.

--P6: Testing invalid course
CODE:

DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(1030, 'XX999', v_message);
    DBMS_OUTPUT.PUT_LINE('P6: ' || v_message);
END;
/
--This test checks whether the system rejects enrollment when the course code does not exist.

--P7: Testing overloaded seats_left functions
CODE:

SELECT reg_util_pkg.seats_left(103) AS BY_ID,
       reg_util_pkg.seats_left('CS202') AS BY_CODE
FROM DUAL;
--This test checks whether the function returns the correct available seats using either the course ID or course code.
 
--P8: Testing score recording
CODE:

DECLARE
    v_enrollment_id NUMBER;
    v_message VARCHAR2(200);
BEGIN
    SELECT ENROLLMENT_ID
    INTO v_enrollment_id
    FROM ENROLLMENTS
    WHERE STUDENT_ID = 1010
      AND COURSE_ID = 103
      AND STATUS = 'Active';

    registrar_pkg.record_score(v_enrollment_id, 87.3, v_message);

    DBMS_OUTPUT.PUT_LINE('P8: ' || v_message);
END;
/
--This test checks whether the system saves a student's score and rounds it to the nearest 0.5 before assigning a grade.

--P9: Testing invalid score rejection
CODE:

DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE('P9: ' || v_message);
END;
/
--This test checks whether the system rejects a score above 100 and keeps the previous score unchanged.

UPDATE STUDENTS SET GPA=2.80 WHERE STUDENT_ID=1010;

--P10: Testing GPA recalculation
CODE:

DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE(
        'P10: ' || v_old_gpa || ' -> ' || v_new_gpa
    );
END;
/
--This test checks whether the system recalculates a student's GPA after recording a score.

--P11: Testing tuition calculations
CODE:

SELECT 1001 AS STUDENT_ID,
       report_pkg.tuition_for_student(1001) AS TUITION
FROM DUAL
UNION ALL
SELECT 1010,
       report_pkg.tuition_for_student(1010)
FROM DUAL;
--This test checks whether the system calculates tuition correctly for two students based on their active course credits.

--P12: Testing session summary
CODE:

BEGIN
    registrar_pkg.print_session_summary;
END;
/
--This test checks whether the system correctly counts successful enrollments, rejected enrollments, saved scores, rejected scores, and GPA updates during the session.

--P13: Testing session reset 
CODE:

BEGIN
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
END;
/
--This test checks whether the system resets all session counters to zero.

--P14: Testing private procedure access
CODE:

BEGIN
    registrar_pkg.can_enroll(1010, 103);
END;
/
--This test checks whether the private can_enroll procedure can be accessed from outside the package. 

--P15: Testing rollback 
CODE:

ROLLBACK;
SELECT COUNT(*) AS TOTAL_ENROLLMENTS
FROM ENROLLMENTS;
SELECT COUNT(*) AS TEST_LOGS
FROM REGISTRAR_LOG
WHERE LOGGED_AT >= TO_DATE('24-NOV-2026', 'DD-MON-YYYY');
--This test checks whether the integration test changes are undone and the database returns to its original state. 