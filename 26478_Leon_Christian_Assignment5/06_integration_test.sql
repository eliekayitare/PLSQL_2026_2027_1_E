-- ============================================================================
-- PHASE 5: Integration Testing
-- Student: Leon Christian | ID: 26478
-- Assignment 5: Registrar Module 2.0 – Packages
-- ============================================================================

SET SERVEROUTPUT ON;

-- ===========================================
-- INTEGRATION TESTS
-- Exercises package calls across registrar_pkg, reg_util_pkg and report_pkg.
-- All DML is rolled back at the end of the test block.
-- ===========================================
DECLARE
    v_message          VARCHAR2(4000);
    v_course_code      courses.course_code%TYPE;
    v_enrollment_id    enrollments.enrollment_id%TYPE;
    v_score            enrollments.score%TYPE;
    v_grade            enrollments.grade%TYPE;
    v_average          NUMBER;
    v_old_gpa          students.gpa%TYPE;
    v_new_gpa          students.gpa%TYPE;
    v_expected_gpa     NUMBER;
    v_last_log_id      registrar_log.log_id%TYPE;
    v_new_log_count    NUMBER;
    v_test_count       PLS_INTEGER := 0;

    PROCEDURE assert_true(
        p_condition IN BOOLEAN,
        p_test_name IN VARCHAR2
    ) IS
    BEGIN
        IF p_condition IS NULL OR NOT p_condition THEN
            RAISE_APPLICATION_ERROR(-20001, 'FAILED: ' || p_test_name);
        END IF;

        v_test_count := v_test_count + 1;
        DBMS_OUTPUT.PUT_LINE('PASS: ' || p_test_name);
    END assert_true;
BEGIN
    SAVEPOINT assignment5_integration_test;
    registrar_pkg.reset_session;

    SELECT NVL(MAX(log_id), 0) INTO v_last_log_id
    FROM registrar_log;

    -- Test shared utility functions and overloads.
    assert_true(reg_util_pkg.letter_grade(90) = 'A', 'R6 grade boundary');
    assert_true(reg_util_pkg.round_score(87.3) = 87.5, 'R5 score rounding');
    assert_true(
        reg_util_pkg.student_name(' john ', 'DOE') = 'John Doe',
        'student_name overload by name parts'
    );
    assert_true(
        reg_util_pkg.seats_left(101) = reg_util_pkg.seats_left('CS101'),
        'seats_left overload by course ID and code'
    );
    assert_true(
        reg_util_pkg.format_rwf(2100000) = 'RWF 2,100,000.00',
        'RWF amount formatting'
    );

    -- Test rejected enrollment for a missing student (R1).
    registrar_pkg.enroll_student(-1, 103, v_message);
    assert_true(
        v_message LIKE 'Rejected: STUDENT NOT FOUND%',
        'missing student enrollment rejection'
    );

    -- Test successful enrollment and duplicate rejection by course code (R1-R3).
    registrar_pkg.enroll_student(1010, 103, v_message);
    assert_true(v_message LIKE 'Enrolled:%', 'enrollment by course ID');

    SELECT course_code INTO v_course_code
    FROM courses
    WHERE course_id = 103;

    registrar_pkg.enroll_student(1010, v_course_code, v_message);
    assert_true(
        v_message LIKE 'Rejected: ALREADY ENROLLED%',
        'duplicate enrollment rejection by course code'
    );

    SELECT enrollment_id INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010 AND course_id = 103;

    -- Test score validation, rounding, grade calculation and persistence (R5-R6).
    registrar_pkg.record_score(v_enrollment_id, 87.3, v_message);
    assert_true(v_message LIKE 'Score saved:%', 'valid score recorded');

    SELECT score, grade INTO v_score, v_grade
    FROM enrollments
    WHERE enrollment_id = v_enrollment_id;

    assert_true(v_score = 87.5 AND v_grade = 'B', 'rounded score and stored grade');

    registrar_pkg.record_score(v_enrollment_id, 101, v_message);
    assert_true(v_message LIKE 'Rejected: Score must be between%', 'out-of-range score rejected');

    SELECT score, grade INTO v_score, v_grade
    FROM enrollments
    WHERE enrollment_id = v_enrollment_id;

    assert_true(v_score = 87.5 AND v_grade = 'B', 'rejected score leaves saved result unchanged');

    -- Test GPA recalculation using the average of graded enrollments (R7).
    SELECT ROUND(AVG(score), 2) INTO v_average
    FROM enrollments
    WHERE student_id = 1010 AND score IS NOT NULL;

    v_expected_gpa := LEAST(
        ROUND(v_average / reg_constants_pkg.c_gpa_divisor, 2),
        reg_constants_pkg.c_gpa_max
    );

    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    assert_true(v_new_gpa = v_expected_gpa, 'GPA recalculation');

    -- Test report package integration (R10).
    assert_true(report_pkg.tuition_for_credits(14) = 2100000, 'tuition for credits');
    assert_true(report_pkg.tuition_for_student(1001) = 2100000, 'tuition for active student enrollments');
    report_pkg.student_transcript(1010);
    report_pkg.course_report('Computer Science');

    -- Test registrar action logging (R8).
    SELECT COUNT(*) INTO v_new_log_count
    FROM registrar_log
    WHERE log_id > v_last_log_id;

    assert_true(v_new_log_count >= 4, 'enrollment and score actions logged');
    registrar_pkg.print_session_summary;

    DBMS_OUTPUT.PUT_LINE('Integration tests passed: ' || v_test_count);
    ROLLBACK TO assignment5_integration_test;
    registrar_pkg.reset_session;
    DBMS_OUTPUT.PUT_LINE('Test DML rolled back.');
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO assignment5_integration_test;
        registrar_pkg.reset_session;
        DBMS_OUTPUT.PUT_LINE('Integration test failed: ' || SQLERRM);
        RAISE;
END;
/