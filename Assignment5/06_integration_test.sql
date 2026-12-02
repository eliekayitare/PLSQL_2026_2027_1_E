-- ===========================================
-- SCRIPT: 06_integration_test.sql
-- Purpose: Integration testing (P1-P15)
-- Author: HIRWA Joshua | ID: 28324
-- ===========================================

SET SERVEROUTPUT ON;
SET SQLBLANKLINES ON;
SET ECHO OFF;
SET AUTOCOMMIT OFF;
SET PAGESIZE 100;
SET LINESIZE 140;

-- Reset counters before testing
BEGIN
    registrar_pkg.reset_session;
END;
/

-- P1 to P12: Single transaction integration test

DECLARE
    v_msg VARCHAR2(400);
    v_p1_enr_id NUMBER;
    v_seats_id NUMBER;
    v_seats_code NUMBER;
    v_score_before NUMBER;
    v_score_after NUMBER;
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
    v_tuition_1001 NUMBER;
    v_tuition_1010 NUMBER;

BEGIN

    -- Prepare test conditions
    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    -- P1: Successful enrollment
    registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE('P1 | ' || v_msg);

    SELECT enrollment_id INTO v_p1_enr_id
    FROM enrollments
    WHERE student_id = 1010
    AND course_id = 103;

    -- P2: Duplicate enrollment
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P2 | ' || v_msg);

    -- P3: GPA too low
    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    DBMS_OUTPUT.PUT_LINE('P3 | ' || v_msg);

    -- P4: Inactive student
    registrar_pkg.enroll_student(1049, 104, v_msg);
    DBMS_OUTPUT.PUT_LINE('P4 | ' || v_msg);

    -- P5: Course full
    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P5 | ' || v_msg);

    -- P6: Course not found
    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    DBMS_OUTPUT.PUT_LINE('P6 | ' || v_msg);

    -- P7: Available seats
    v_seats_id := reg_util_pkg.seats_left(103);
    v_seats_code := reg_util_pkg.seats_left('CS202');

    DBMS_OUTPUT.PUT_LINE(
        'P7 | seats_left(103)=' || v_seats_id ||
        ', seats_left(''CS202'')=' || v_seats_code
    );

    -- P8: Record valid score
    registrar_pkg.record_score(
        v_p1_enr_id, 87.3, v_msg
    );

    DBMS_OUTPUT.PUT_LINE(
        'P8 | (enrollment_id=' ||
        v_p1_enr_id || ') ' || v_msg
    );

    -- P9: Reject invalid score
    SELECT score INTO v_score_before
    FROM enrollments
    WHERE enrollment_id = 5;

    registrar_pkg.record_score(5, 105, v_msg);

    SELECT score INTO v_score_after
    FROM enrollments
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE(
        'P9 | ' || v_msg ||
        ' | score before=' ||
        NVL(TO_CHAR(v_score_before), 'NULL') ||
        ', after=' ||
        NVL(TO_CHAR(v_score_after), 'NULL')
    );

    -- P10: Recalculate GPA
    registrar_pkg.recalculate_gpa(
        1010, v_old_gpa, v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'P10 | GPA ' ||
        TO_CHAR(v_old_gpa, 'FM0.00') ||
        ' -> ' ||
        TO_CHAR(v_new_gpa, 'FM0.00')
    );

    -- P11: Tuition calculations
    v_tuition_1001 :=
        report_pkg.tuition_for_student(1001);

    v_tuition_1010 :=
        report_pkg.tuition_for_student(1010);

    DBMS_OUTPUT.PUT_LINE(
        'P11 | 1001=' ||
        reg_util_pkg.format_rwf(v_tuition_1001) ||
        ', 1010=' ||
        reg_util_pkg.format_rwf(v_tuition_1010)
    );

    -- P12: Session summary before rollback
    DBMS_OUTPUT.PUT_LINE('P12 | Session summary:');

    registrar_pkg.print_session_summary;

END;
/

-- Rollback all test changes
ROLLBACK;

-- README Question 3: Counters after rollback
BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'Post-ROLLBACK session summary:'
    );

    registrar_pkg.print_session_summary;
END;
/

-- P13: Reset session counters
BEGIN
    registrar_pkg.reset_session;

    DBMS_OUTPUT.PUT_LINE(
        'P13 | Session summary after reset:'
    );

    registrar_pkg.print_session_summary;
END;
/

-- P14: Test private function accessibility
-- Expected error: PLS-00302
-- Commented out after capturing the screenshot.

-- DECLARE
--     v_test VARCHAR2(50);
-- BEGIN
--     v_test := registrar_pkg.can_enroll(1010, 103);
-- END;
-- /

-- P15: Verify database restoration

SELECT COUNT(*) AS enrollments_after_rollback
FROM enrollments;

SELECT COUNT(*) AS registrar_log_rows_after_rollback
FROM registrar_log;