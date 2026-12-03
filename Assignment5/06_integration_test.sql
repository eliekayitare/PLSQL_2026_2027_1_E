SET SERVEROUTPUT ON;

-- ===========================================
-- PHASE 5.1: INTEGRATION TEST
-- Tests P1 to P15
-- ===========================================

-- Prepare test conditions
UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

UPDATE courses
SET max_students = 3
WHERE course_id = 115;


-- P1: Enroll student using course ID
DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.enroll_student(1010, 103, v_message);
    DBMS_OUTPUT.PUT_LINE('P1: ' || v_message);
END;
/


-- P2: Test duplicate enrollment using course code
DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.enroll_student(1001, 'CS101', v_message);
    DBMS_OUTPUT.PUT_LINE('P2: ' || v_message);
END;
/


-- P3: Test GPA requirement for a 500-level course
DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.enroll_student(1016, 'CS501', v_message);
    DBMS_OUTPUT.PUT_LINE('P3: ' || v_message);
END;
/


-- P4: Test enrollment for an inactive student
DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.enroll_student(1049, 104, v_message);
    DBMS_OUTPUT.PUT_LINE('P4: ' || v_message);
END;
/


-- P5: Test course capacity
DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.enroll_student(1020, 'ENG101', v_message);
    DBMS_OUTPUT.PUT_LINE('P5: ' || v_message);
END;
/


-- P6: Test invalid course code
DECLARE
    v_message VARCHAR2(4000);
BEGIN
    registrar_pkg.enroll_student(1030, 'XX999', v_message);
    DBMS_OUTPUT.PUT_LINE('P6: ' || v_message);
END;
/


-- P7: Test seats_left using course ID and course code
SELECT
    reg_util_pkg.seats_left(103) AS seats_by_id,
    reg_util_pkg.seats_left('CS202') AS seats_by_code
FROM dual;


-- P8: Record a valid score for the enrollment created in P1
DECLARE
    v_enrollment_id NUMBER;
    v_message       VARCHAR2(4000);
BEGIN
    SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103
      AND status = 'Active';

    registrar_pkg.record_score(v_enrollment_id, 87.3, v_message);

    DBMS_OUTPUT.PUT_LINE('P8: ' || v_message);
END;
/


-- P9: Reject an invalid score and check that the score is unchanged
DECLARE
    v_old_score NUMBER;
    v_new_score NUMBER;
    v_message   VARCHAR2(4000);
BEGIN
    SELECT score
    INTO v_old_score
    FROM enrollments
    WHERE enrollment_id = 5;

    registrar_pkg.record_score(5, 105, v_message);

    SELECT score
    INTO v_new_score
    FROM enrollments
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE('P9: ' || v_message);
    DBMS_OUTPUT.PUT_LINE('Score before: ' || NVL(TO_CHAR(v_old_score), 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Score after: ' || NVL(TO_CHAR(v_new_score), 'NULL'));
END;
/


-- P10: Recalculate GPA for student 1010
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
        TO_CHAR(v_old_gpa, 'FM990.00') ||
        ' to ' ||
        TO_CHAR(v_new_gpa, 'FM990.00')
    );
END;
/


-- P11: Test tuition for students 1001 and 1010
SELECT
    1001 AS student_id,
    report_pkg.tuition_for_student(1001) AS tuition
FROM dual
UNION ALL
SELECT
    1010,
    report_pkg.tuition_for_student(1010)
FROM dual;


-- P12: Print session summary
BEGIN
    DBMS_OUTPUT.PUT_LINE('P12: SESSION SUMMARY');
    registrar_pkg.print_session_summary;
END;
/


-- P13: Reset session counters and print summary
BEGIN
    registrar_pkg.reset_session;

    DBMS_OUTPUT.PUT_LINE('P13: SESSION AFTER RESET');
    registrar_pkg.print_session_summary;
END;
/


-- P14: Private routine access test
-- This call is intentionally commented out because can_enroll
-- is private and cannot be called outside registrar_pkg.
--
-- BEGIN
--     DBMS_OUTPUT.PUT_LINE(registrar_pkg.can_enroll(1010, 103));
-- END;
-- /
--
-- Run the uncommented call separately in a worksheet if you
-- need the PLS-00302 compilation-error screenshot.


-- P15: Roll back all integration test data changes
ROLLBACK;

-- Verify that the original data has been restored

SELECT COUNT(*) AS enrollment_count
FROM enrollments;

SELECT COUNT(*) AS log_count
FROM registrar_log;

SELECT student_id, status
FROM students
WHERE student_id = 1049;

SELECT course_id, course_code, max_students
FROM courses
WHERE course_id = 115;

-- Check session counters after rollback
BEGIN
    DBMS_OUTPUT.PUT_LINE('P15: SESSION SUMMARY AFTER ROLLBACK');
    registrar_pkg.print_session_summary;
END;
/






BEGIN
    DBMS_OUTPUT.PUT_LINE(registrar_pkg.can_enroll(1010, 103));
END;
/