
-- ============================================================
-- 06_integration_test.sql
-- Phase 5.1: Registrar Package Integration Test
-- Run as a script using F5. Do not COMMIT.
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE
    v_initial_enrollments NUMBER;
    v_initial_logs        NUMBER;
    v_final_enrollments   NUMBER;
    v_final_logs          NUMBER;

    v_message             VARCHAR2(200);
    v_enrollment_id       NUMBER;
    v_seats_id            NUMBER;
    v_seats_code          NUMBER;
    v_old_gpa              NUMBER;
    v_new_gpa              NUMBER;
    v_score_before         NUMBER;
    v_score_after          NUMBER;
    v_deleted              NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('===== PHASE 5.1 INTEGRATION TEST =====');

    -- Record starting data counts
    SELECT COUNT(*) INTO v_initial_enrollments FROM enrollments;
    SELECT COUNT(*) INTO v_initial_logs FROM registrar_log;

    DBMS_OUTPUT.PUT_LINE('Starting enrollments: ' || v_initial_enrollments);
    DBMS_OUTPUT.PUT_LINE('Starting log rows: ' || v_initial_logs);

    -- --------------------------------------------------------
    -- Prepare test conditions
    -- --------------------------------------------------------
    UPDATE students
    SET status = 'Active'
    WHERE student_id = 1049;

    UPDATE courses
    SET max_students = 35
    WHERE course_id = 115;

    -- Temporary workaround for P1: remove the existing row
    -- blocking enrollment of student 1010 into course 103.
    DELETE FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;

    v_deleted := SQL%ROWCOUNT;
    DBMS_OUTPUT.PUT_LINE(
        'Temporary blocking rows removed: ' || v_deleted
    );

    -- ========================================================
    -- P1: Enroll student 1010 in course 103
    -- ========================================================
    registrar_pkg.enroll_student(1010, 103, v_message);
    DBMS_OUTPUT.PUT_LINE('P1: ' || v_message);

    SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;

    DBMS_OUTPUT.PUT_LINE('P1 enrollment ID: ' || v_enrollment_id);

    -- ========================================================
    -- P2: Already enrolled
    -- ========================================================
    registrar_pkg.enroll_student(1001, 'CS101', v_message);
    DBMS_OUTPUT.PUT_LINE('P2: ' || v_message);

    -- ========================================================
    -- P3: GPA too low
    -- ========================================================
    registrar_pkg.enroll_student(1016, 'CS501', v_message);
    DBMS_OUTPUT.PUT_LINE('P3: ' || v_message);

    -- ========================================================
    -- P4: Student not active
    -- ========================================================
    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    registrar_pkg.enroll_student(1049, 104, v_message);
    DBMS_OUTPUT.PUT_LINE('P4: ' || v_message);

    -- ========================================================
    -- P5: Course full
    -- ========================================================
    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    registrar_pkg.enroll_student(1020, 'ENG101', v_message);
    DBMS_OUTPUT.PUT_LINE('P5: ' || v_message);

    -- ========================================================
    -- P6: Course not found
    -- ========================================================
    registrar_pkg.enroll_student(1030, 'XX999', v_message);
    DBMS_OUTPUT.PUT_LINE('P6: ' || v_message);

    -- ========================================================
    -- P7: Seats left
    -- ========================================================
    v_seats_id := reg_util_pkg.seats_left(103);
    v_seats_code := reg_util_pkg.seats_left('CS202');

    DBMS_OUTPUT.PUT_LINE('P7 seats left by ID: ' || v_seats_id);
    DBMS_OUTPUT.PUT_LINE('P7 seats left by code: ' || v_seats_code);

    -- ========================================================
    -- P8: Record score for P1 enrollment
    -- ========================================================
    registrar_pkg.record_score(v_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE('P8: ' || v_message);

    -- ========================================================
    -- P9: Invalid score must be rejected and unchanged
    -- ========================================================
    SELECT score
    INTO v_score_before
    FROM enrollments
    WHERE enrollment_id = 5;

    registrar_pkg.record_score(5, 105, v_message);
    DBMS_OUTPUT.PUT_LINE('P9: ' || v_message);

    SELECT score
    INTO v_score_after
    FROM enrollments
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE(
        'P9 score before: ' ||
        NVL(TO_CHAR(v_score_before), 'NULL')
    );

    DBMS_OUTPUT.PUT_LINE(
        'P9 score after: ' ||
        NVL(TO_CHAR(v_score_after), 'NULL')
    );

    -- ========================================================
    -- P10: Recalculate GPA
    -- ========================================================
    registrar_pkg.recalculate_gpa(
        1010,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'P10 GPA: ' ||
        TO_CHAR(v_old_gpa, 'FM0.00') ||
        ' -> ' ||
        TO_CHAR(v_new_gpa, 'FM0.00')
    );

    -- ========================================================
    -- P11: Tuition
    -- ========================================================
    DBMS_OUTPUT.PUT_LINE(
        'P11 student 1001 tuition: ' ||
        report_pkg.tuition_for_student(1001)
    );

    DBMS_OUTPUT.PUT_LINE(
        'P11 student 1010 tuition: ' ||
        report_pkg.tuition_for_student(1010)
    );

    -- ========================================================
    -- P12: Session summary
    -- ========================================================
    DBMS_OUTPUT.PUT_LINE('P12: SESSION SUMMARY');
    registrar_pkg.print_session_summary;

    -- ========================================================
    -- P13: Reset session and print summary
    -- ========================================================
    registrar_pkg.reset_session;

    DBMS_OUTPUT.PUT_LINE('P13: AFTER RESET');
    registrar_pkg.print_session_summary;

    -- ========================================================
    -- P14: Private helper check
    -- ========================================================
    DBMS_OUTPUT.PUT_LINE(
        'P14: can_enroll is private; test the direct call separately.'
    );

    -- To demonstrate PLS-00302, uncomment the following line,
    -- run it separately, capture the compile error, then comment
    -- it again. Do not leave it uncommented in this script.
    -- registrar_pkg.can_enroll(1010, 103);

    -- ========================================================
    -- Roll back all test changes
    -- ========================================================
    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('P15: ROLLBACK COMPLETED');

    SELECT COUNT(*) INTO v_final_enrollments FROM enrollments;
    SELECT COUNT(*) INTO v_final_logs FROM registrar_log;

    DBMS_OUTPUT.PUT_LINE(
        'Starting enrollments: ' || v_initial_enrollments
    );
    DBMS_OUTPUT.PUT_LINE(
        'Enrollments after rollback: ' || v_final_enrollments
    );

    DBMS_OUTPUT.PUT_LINE(
        'Starting log rows: ' || v_initial_logs
    );
    DBMS_OUTPUT.PUT_LINE(
        'Log rows after rollback: ' || v_final_logs
    );

    IF v_initial_enrollments = v_final_enrollments
       AND v_initial_logs = v_final_logs THEN
        DBMS_OUTPUT.PUT_LINE(
            'PASS: Enrollment and log counts restored.'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'FAIL: Counts differ after rollback.'
        );
    END IF;

    
END;
/
