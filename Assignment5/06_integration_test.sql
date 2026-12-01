-- Assignment 5: Registrar Module 2.0
-- Phase 5.1: Integration tests
-- Author: Ghislaine Isimbi | ID: 28036

SET SERVEROUTPUT ON
SET LINESIZE 150

VARIABLE log_count_before NUMBER

BEGIN
    SELECT COUNT(*)
    INTO :log_count_before
    FROM registrar_log;
END;
/

DECLARE
    v_message       VARCHAR2(400);
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_score_before  enrollments.score%TYPE;
    v_score_after   enrollments.score%TYPE;
    v_old_gpa       NUMBER;
    v_new_gpa       NUMBER;
BEGIN
    registrar_pkg.reset_session;

    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    registrar_pkg.enroll_student(1010, 103, v_message);
    DBMS_OUTPUT.PUT_LINE('P1 | ' || v_message);

    registrar_pkg.enroll_student(1001, 'CS101', v_message);
    DBMS_OUTPUT.PUT_LINE('P2 | ' || v_message);

    registrar_pkg.enroll_student(1016, 'CS501', v_message);
    DBMS_OUTPUT.PUT_LINE('P3 | ' || v_message);

    registrar_pkg.enroll_student(1049, 104, v_message);
    DBMS_OUTPUT.PUT_LINE('P4 | ' || v_message);

    registrar_pkg.enroll_student(1020, 'ENG101', v_message);
    DBMS_OUTPUT.PUT_LINE('P5 | ' || v_message);

    registrar_pkg.enroll_student(1030, 'XX999', v_message);
    DBMS_OUTPUT.PUT_LINE('P6 | ' || v_message);

    DBMS_OUTPUT.PUT_LINE(
        'P7 | Seats by ID: ' || reg_util_pkg.seats_left(103)
        || ' | Seats by code: ' || reg_util_pkg.seats_left('CS202')
    );

    SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;

    registrar_pkg.record_score(v_enrollment_id, 87.3, v_message);
    DBMS_OUTPUT.PUT_LINE('P8 | ' || v_message);

    SELECT score
    INTO v_score_before
    FROM enrollments
    WHERE enrollment_id = 5;

    registrar_pkg.record_score(5, 105, v_message);

    SELECT score
    INTO v_score_after
    FROM enrollments
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE(
        'P9 | ' || v_message
        || ' | Before: ' || NVL(TO_CHAR(v_score_before), 'NULL')
        || ' | After: ' || NVL(TO_CHAR(v_score_after), 'NULL')
    );

    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE(
        'P10 | GPA: ' || TO_CHAR(v_old_gpa, 'FM0.00')
        || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00')
    );

    DBMS_OUTPUT.PUT_LINE(
        'P11 | 1001: ' || reg_util_pkg.format_rwf(
            report_pkg.tuition_for_student(1001)
        )
        || ' | 1010: ' || reg_util_pkg.format_rwf(
            report_pkg.tuition_for_student(1010)
        )
    );

    DBMS_OUTPUT.PUT_LINE('P12 | Session summary before rollback');
    registrar_pkg.print_session_summary;

    ROLLBACK;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
/

PROMPT === Session summary after rollback, before reset ===

BEGIN
    registrar_pkg.print_session_summary;
END;
/

PROMPT === P13 - Session summary after reset ===

BEGIN
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
END;
/

-- P14 was run separately for the screenshot.
-- Expected: PLS-00302: component 'CAN_ENROLL' must be declared.
-- DECLARE
--     v_result VARCHAR2(30);
-- BEGIN
--     v_result := registrar_pkg.can_enroll(1010, 103);
-- END;
-- /

PROMPT === P15 - Verify rollback ===

SELECT COUNT(*) AS enrollment_count
FROM enrollments;

SELECT :log_count_before AS log_rows_before,
       COUNT(*) AS log_rows_after,
       COUNT(*) - :log_count_before AS net_new_log_rows
FROM registrar_log;