
SET SERVEROUTPUT ON;

-- ==========================================
-- PHASE 5: INTEGRATION TEST
-- ==========================================

-- Save the original database state
SAVEPOINT integration_test_start;

-- Prepare the required test records
UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

-- Reset counters before testing
BEGIN
    registrar_pkg.reset_session;
END;
/

-- ==========================================
-- P1 TO P13: INTEGRATION TESTS
-- ==========================================

DECLARE
    v_message       VARCHAR2(200);
    v_enrollment_id NUMBER;
    v_old_gpa       NUMBER;
    v_new_gpa       NUMBER;
    v_seats_id      NUMBER;
    v_seats_code    NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('========== P1: ENROLL BY COURSE ID ==========');

    registrar_pkg.enroll_student(1010, 103, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    -- Get the new enrollment ID for P8
    SELECT MAX(enrollment_id)
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;

    DBMS_OUTPUT.PUT_LINE('New enrollment ID: ' || v_enrollment_id);


    DBMS_OUTPUT.PUT_LINE('========== P2: DUPLICATE ENROLLMENT ==========');

    registrar_pkg.enroll_student(1001, 'CS101', v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);


    DBMS_OUTPUT.PUT_LINE('========== P3: GPA TOO LOW ==========');

    registrar_pkg.enroll_student(1016, 'CS501', v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);


    DBMS_OUTPUT.PUT_LINE('========== P4: STUDENT NOT ACTIVE ==========');

    registrar_pkg.enroll_student(1049, 104, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);


    DBMS_OUTPUT.PUT_LINE('========== P5: COURSE FULL ==========');

    registrar_pkg.enroll_student(1020, 'ENG101', v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);


    DBMS_OUTPUT.PUT_LINE('========== P6: COURSE NOT FOUND ==========');

    registrar_pkg.enroll_student(1030, 'XX999', v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);


    DBMS_OUTPUT.PUT_LINE('========== P7: SEATS LEFT OVERLOADS ==========');

    v_seats_id := reg_util_pkg.seats_left(103);
    v_seats_code := reg_util_pkg.seats_left('CS202');

    DBMS_OUTPUT.PUT_LINE('Seats by course ID: ' || v_seats_id);
    DBMS_OUTPUT.PUT_LINE('Seats by course code: ' || v_seats_code);


    DBMS_OUTPUT.PUT_LINE('========== P8: SAVE VALID SCORE ==========');

    registrar_pkg.record_score(v_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);


    DBMS_OUTPUT.PUT_LINE('========== P9: REJECT INVALID SCORE ==========');

    registrar_pkg.record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);


    DBMS_OUTPUT.PUT_LINE('========== P10: RECALCULATE GPA ==========');

    registrar_pkg.recalculate_gpa(
        1010,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE('Old GPA: ' || v_old_gpa);
    DBMS_OUTPUT.PUT_LINE('New GPA: ' || v_new_gpa);


    DBMS_OUTPUT.PUT_LINE('========== P11: TUITION CALCULATIONS ==========');

    DBMS_OUTPUT.PUT_LINE(
        'Student 1001: ' ||
        reg_util_pkg.format_rwf(
            report_pkg.tuition_for_student(1001)
        )
    );

    DBMS_OUTPUT.PUT_LINE(
        'Student 1010: ' ||
        reg_util_pkg.format_rwf(
            report_pkg.tuition_for_student(1010)
        )
    );


    DBMS_OUTPUT.PUT_LINE('========== P12: SESSION SUMMARY ==========');

    registrar_pkg.print_session_summary;


    DBMS_OUTPUT.PUT_LINE('========== P13: RESET SESSION ==========');

    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;

END;
/

-- ==========================================
-- P14: PRIVATE PROCEDURE ACCESS TEST
-- ==========================================

-- Run this statement separately to demonstrate
-- that can_enroll is private and cannot be called
-- outside registrar_pkg.
--
-- SELECT registrar_pkg.can_enroll(1010, 103)
-- FROM dual;
--
-- Expected error: PLS-00302
-- component 'CAN_ENROLL' must be declared.

-- ==========================================
-- P15: ROLLBACK TEST
-- ==========================================

ROLLBACK TO integration_test_start;

PROMPT ==========================================
PROMPT DATABASE RESTORED AFTER ROLLBACK
PROMPT ==========================================

SELECT COUNT(*) AS total_enrollments
FROM enrollments;

SELECT student_id, status
FROM students
WHERE student_id = 1049;

SELECT course_id, course_code, max_students
FROM courses
WHERE course_id = 115;

PROMPT Integration test completed.
