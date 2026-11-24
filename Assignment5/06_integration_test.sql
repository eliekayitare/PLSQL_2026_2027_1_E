
-- =========================================================
-- AUCA - Database Development with PL/SQL
-- Assignment 5: Registrar Module 2.0
-- Phase 5.2: Integration Testing
-- Student ID: 26233
-- =========================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

-- Store the enrollment ID created by P1.
VARIABLE v_p1_enrollment_id NUMBER;

-- ---------------------------------------------------------
-- START INTEGRATION TESTS
-- ---------------------------------------------------------

BEGIN
    registrar_pkg.reset_session;
END;
/

SAVEPOINT integration_start;

-- ---------------------------------------------------------
-- P1: Enroll student 1010 in CS202 (course ID 103)
-- ---------------------------------------------------------

PROMPT
PROMPT ===== P1: SUCCESSFUL ENROLLMENT =====

DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1010,
        p_course_id  => 103,
        p_message    => v_message
    );

    -- Retrieve the enrollment created by P1.
    SELECT MAX(enrollment_id)
    INTO :v_p1_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103
      AND status = 'Active';

    DBMS_OUTPUT.PUT_LINE(v_message);
    DBMS_OUTPUT.PUT_LINE(
        'P1 enrollment ID: ' || :v_p1_enrollment_id
    );
END;
/

-- ---------------------------------------------------------
-- P2: Reject duplicate enrollment
-- ---------------------------------------------------------

PROMPT
PROMPT ===== P2: DUPLICATE ENROLLMENT =====

DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1001,
        p_course_id  => 101,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

-- ---------------------------------------------------------
-- P3: Reject student with insufficient GPA for CS501
-- ---------------------------------------------------------

PROMPT
PROMPT ===== P3: GPA ELIGIBILITY TEST =====

DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1016,
        p_course_id  => 110,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

-- ---------------------------------------------------------
-- P4: Reject inactive student
-- ---------------------------------------------------------

PROMPT
PROMPT ===== P4: INACTIVE STUDENT TEST =====

UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1049,
        p_course_id  => 103,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

UPDATE students
SET status = 'Active'
WHERE student_id = 1049;

-- ---------------------------------------------------------
-- P5: Reject enrollment when ENG101 is full
-- ---------------------------------------------------------

PROMPT
PROMPT ===== P5: COURSE FULL TEST =====

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1020,
        p_course_id  => 115,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

UPDATE courses
SET max_students = 35
WHERE course_id = 115;

-- ---------------------------------------------------------
-- P6: Reject invalid course code
-- ---------------------------------------------------------

PROMPT
PROMPT ===== P6: INVALID COURSE CODE =====

DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id  => 1030,
        p_course_code => 'XX999',
        p_message     => v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

-- ---------------------------------------------------------
-- P7: Check seats_left using course ID and course code
-- Expected: 14 seats for both calls.
-- ---------------------------------------------------------

PROMPT
PROMPT ===== P7: SEATS LEFT TEST =====

BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'Seats left using course ID 103: ' ||
        reg_util_pkg.seats_left(103)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Seats left using course code CS202: ' ||
        reg_util_pkg.seats_left('CS202')
    );
END;
/

-- ---------------------------------------------------------
-- P8: Record a valid score for the enrollment P1 created
-- Expected: 87.3 rounds to 87.5 (B).
-- ---------------------------------------------------------

PROMPT
PROMPT ===== P8: VALID SCORE TEST =====

DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.record_score(
        p_enrollment_id => :v_p1_enrollment_id,
        p_score         => 87.3,
        p_message       => v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

-- ---------------------------------------------------------
-- P9: Reject an invalid score for the same P1 enrollment
-- ---------------------------------------------------------

PROMPT
PROMPT ===== P9: INVALID SCORE TEST =====

DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.record_score(
        p_enrollment_id => :v_p1_enrollment_id,
        p_score         => 105,
        p_message       => v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

-- ---------------------------------------------------------
-- P10: Recalculate GPA for student 1010
-- Expected: 2.80 to 3.05.
-- ---------------------------------------------------------

PROMPT
PROMPT ===== P10: GPA RECALCULATION =====

DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    registrar_pkg.recalculate_gpa(
        p_student_id => 1010,
        p_old_gpa     => v_old_gpa,
        p_new_gpa     => v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE('Old GPA: ' || v_old_gpa);
    DBMS_OUTPUT.PUT_LINE('New GPA: ' || v_new_gpa);
END;
/

-- ---------------------------------------------------------
-- P11: Calculate tuition for students 1001 and 1010
-- ---------------------------------------------------------

PROMPT
PROMPT ===== P11: TUITION TEST =====

BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'Student 1001 tuition: ' ||
        report_pkg.tuition_for_student(1001)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Student 1010 tuition: ' ||
        report_pkg.tuition_for_student(1010)
    );
END;
/

-- ---------------------------------------------------------
-- P12: Print session summary
-- ---------------------------------------------------------

PROMPT
PROMPT ===== P12: SESSION SUMMARY =====

BEGIN
    registrar_pkg.print_session_summary;
END;
/

-- ---------------------------------------------------------
-- P13: Reset session counters
-- ---------------------------------------------------------

PROMPT
PROMPT ===== P13: RESET SESSION =====

BEGIN
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
END;
/

-- ---------------------------------------------------------
-- P14: Confirm private routine cannot be accessed
-- ---------------------------------------------------------

PROMPT
PROMPT ===== P14: PRIVATE ROUTINE ACCESS TEST =====

BEGIN
    EXECUTE IMMEDIATE
        'DECLARE
             v_result VARCHAR2(100);
         BEGIN
             v_result := registrar_pkg.can_enroll(1010, 103);
         END;';

    DBMS_OUTPUT.PUT_LINE(
        'Unexpected: private routine was accessible.'
    );

EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE(
            'Expected private routine access error: ' || SQLERRM
        );
END;
/

-- ---------------------------------------------------------
-- P15: Attempt duplicate enrollment before rollback
-- ---------------------------------------------------------

PROMPT
PROMPT ===== P15: ROLLBACK TEST =====

DECLARE
    v_message VARCHAR2(400);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1001,
        p_course_id  => 101,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

PROMPT
PROMPT ===== SESSION SUMMARY BEFORE ROLLBACK =====

BEGIN
    registrar_pkg.print_session_summary;
END;
/

-- ---------------------------------------------------------
-- ROLLBACK ALL INTEGRATION TEST DATA CHANGES
-- ---------------------------------------------------------

PROMPT
PROMPT ===== ROLLING BACK TEST CHANGES =====

ROLLBACK;

PROMPT
PROMPT ===== SESSION SUMMARY AFTER ROLLBACK =====

BEGIN
    registrar_pkg.print_session_summary;
END;
/

-- ---------------------------------------------------------
-- FINAL DATABASE VERIFICATION
-- Expected: 75 enrollments and 0 registrar log rows.
-- ---------------------------------------------------------

PROMPT
PROMPT ===== FINAL DATABASE VERIFICATION =====

SELECT COUNT(*) AS total_enrollments
FROM enrollments;

SELECT COUNT(*) AS registrar_log_rows
FROM registrar_log;

SELECT student_id, status, gpa
FROM students
WHERE student_id IN (1010, 1049)
ORDER BY student_id;

SELECT course_id, course_code, max_students
FROM courses
WHERE course_id = 115;

SELECT enrollment_id, student_id, course_id, score, grade, status
FROM enrollments
WHERE student_id = 1010
ORDER BY enrollment_id;

PROMPT
PROMPT ===== INTEGRATION TEST SCRIPT COMPLETED =====
