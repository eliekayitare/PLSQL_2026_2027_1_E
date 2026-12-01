
-- =========================================================
-- ASSIGNMENT 5 - PHASE 5
-- Integration Test: Registrar Module 2.0
-- =========================================================

SET SERVEROUTPUT ON;

-- Prepare test conditions
UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

DECLARE
    v_message       VARCHAR2(400);
    v_enrollment_id NUMBER;
    v_old_score     NUMBER;
    v_new_score     NUMBER;
    v_old_gpa       NUMBER;
    v_new_gpa       NUMBER;
    v_tuition       NUMBER;
    v_seats_id      NUMBER;
    v_seats_code    NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('======================================');
    DBMS_OUTPUT.PUT_LINE('PHASE 5 INTEGRATION TEST');
    DBMS_OUTPUT.PUT_LINE('======================================');

    -- P1: Enrollment by course ID
    DBMS_OUTPUT.PUT_LINE('P1 - Enrollment by course ID');
    registrar_pkg.enroll_student(1010, 103, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103
    ORDER BY enrollment_id DESC
    FETCH FIRST 1 ROW ONLY;

    -- P2: Duplicate enrollment
    DBMS_OUTPUT.PUT_LINE('P2 - Duplicate enrollment');
    registrar_pkg.enroll_student(1001, 'CS101', v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    -- P3: GPA too low for 500-level course
    DBMS_OUTPUT.PUT_LINE('P3 - GPA eligibility');
    registrar_pkg.enroll_student(1016, 'CS501', v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    -- P4: Student not Active
    DBMS_OUTPUT.PUT_LINE('P4 - Student status');
    registrar_pkg.enroll_student(1049, 104, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    -- P5: Course full
    DBMS_OUTPUT.PUT_LINE('P5 - Course capacity');
    registrar_pkg.enroll_student(1020, 'ENG101', v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    -- P6: Course not found
    DBMS_OUTPUT.PUT_LINE('P6 - Missing course');
    registrar_pkg.enroll_student(1030, 'XX999', v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    -- P7: Both seats_left versions
    DBMS_OUTPUT.PUT_LINE('P7 - Seats left');

    v_seats_id := reg_util_pkg.seats_left(103);
    v_seats_code := reg_util_pkg.seats_left('CS202');

    DBMS_OUTPUT.PUT_LINE('Course ID 103: ' || v_seats_id);
    DBMS_OUTPUT.PUT_LINE('Course CS202: ' || v_seats_code);

    -- P8: Valid score
    DBMS_OUTPUT.PUT_LINE('P8 - Valid score');
    registrar_pkg.record_score(v_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    -- P9: Invalid score
    DBMS_OUTPUT.PUT_LINE('P9 - Invalid score');

    SELECT score
    INTO v_old_score
    FROM enrollments
    WHERE enrollment_id = 5;

    registrar_pkg.record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);

    SELECT score
    INTO v_new_score
    FROM enrollments
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE(
        'Score before: ' || NVL(TO_CHAR(v_old_score), 'NULL')
    );
    DBMS_OUTPUT.PUT_LINE(
        'Score after: ' || NVL(TO_CHAR(v_new_score), 'NULL')
    );

    -- P10: Recalculate GPA
    DBMS_OUTPUT.PUT_LINE('P10 - Recalculate GPA');

    registrar_pkg.recalculate_gpa(
        1010,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'GPA before: ' || v_old_gpa ||
        ' | GPA after: ' || v_new_gpa
    );

    -- P11: Tuition
    DBMS_OUTPUT.PUT_LINE('P11 - Tuition');

    v_tuition := report_pkg.tuition_for_student(1001);
    DBMS_OUTPUT.PUT_LINE(
        'Student 1001: ' || reg_util_pkg.format_rwf(v_tuition)
    );

    v_tuition := report_pkg.tuition_for_student(1010);
    DBMS_OUTPUT.PUT_LINE(
        'Student 1010: ' || reg_util_pkg.format_rwf(v_tuition)
    );

    -- P12: Session summary
    DBMS_OUTPUT.PUT_LINE('P12 - Session summary');
    registrar_pkg.print_session_summary;

  
   

    DBMS_OUTPUT.PUT_LINE('======================================');
    DBMS_OUTPUT.PUT_LINE('INTEGRATION TEST BLOCK COMPLETED');
    DBMS_OUTPUT.PUT_LINE('======================================');
END;
/

-- P13: Reset session counters
BEGIN
    DBMS_OUTPUT.PUT_LINE('P13 - Reset session');
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
END;
/

-- P14 will be tested separately.

-- P15: Roll back all database test changes
ROLLBACK;
-- Check package session counters after rollback
BEGIN
    DBMS_OUTPUT.PUT_LINE('SESSION SUMMARY AFTER ROLLBACK (BEFORE RESET)');
    registrar_pkg.print_session_summary;
END;
/
-- Verify original enrollment count
SELECT COUNT(*) AS enrollments_after_rollback
FROM enrollments;

-- Verify no test log rows remain
SELECT COUNT(*) AS test_log_rows_after_rollback
FROM registrar_log
WHERE student_id IN (1010, 1001, 1016, 1049, 1020, 1030);

-- README QUESTION 3:
-- Print the session summary after rollback.
-- Counters are package session variables, not table data.
-- Therefore, ROLLBACK does not reset them.
BEGIN
    DBMS_OUTPUT.PUT_LINE('SESSION SUMMARY AFTER ROLLBACK');
    registrar_pkg.print_session_summary;
END;
/



BEGIN
    DBMS_OUTPUT.PUT_LINE(
        registrar_pkg.can_enroll(1010, 103)
    );
END;
/
-- P13: Reset session counters
BEGIN
    DBMS_OUTPUT.PUT_LINE('P13 - Reset session');
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
END;
/
