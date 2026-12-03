SET SERVEROUTPUT ON;
SET DEFINE OFF;

-- ============================================================================
-- SCRIPT : 06_integration_test.sql
-- Phase  : 5.1 - End-to-End Package Integration Test (Assignment 5)
-- Schema : lecturer (XEPDB1)
-- Author : [Your Name] | ID: [Your ID]
-- ============================================================================

DECLARE
    v_msg         VARCHAR2(400);
    v_old_gpa     NUMBER;
    v_new_gpa     NUMBER;
    v_stu_id      students.student_id%TYPE;
    v_course_id   courses.course_id%TYPE;
    v_course_code courses.course_code%TYPE;
    v_enr_id      enrollments.enrollment_id%TYPE;
BEGIN
    SELECT MIN(student_id) INTO v_stu_id FROM students;
    SELECT MIN(course_id) INTO v_course_id FROM courses;
    SELECT course_code INTO v_course_code FROM courses WHERE course_id = v_course_id;
    SELECT MIN(enrollment_id) INTO v_enr_id FROM enrollments;

    DBMS_OUTPUT.PUT_LINE('--- Enrollment Tests (ID and Course Code Overloads) ---');
    registrar_pkg.enroll_student(v_stu_id, v_course_id, v_msg);
    DBMS_OUTPUT.PUT_LINE('Enroll by ID   : ' || v_msg);

    registrar_pkg.enroll_student(v_stu_id, v_course_code, v_msg);
    DBMS_OUTPUT.PUT_LINE('Enroll by Code : ' || v_msg);

    registrar_pkg.enroll_student(999999, v_course_id, v_msg);
    DBMS_OUTPUT.PUT_LINE('Invalid Student: ' || v_msg);

    DBMS_OUTPUT.PUT_LINE('--- Score Recording Tests ---');
    IF v_enr_id IS NOT NULL THEN
        registrar_pkg.record_score(v_enr_id, 87.3, v_msg);
        DBMS_OUTPUT.PUT_LINE('Valid Score    : ' || v_msg);
    END IF;

    registrar_pkg.record_score(NVL(v_enr_id, 1), 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('High Score     : ' || v_msg);

    registrar_pkg.record_score(999999, 80, v_msg);
    DBMS_OUTPUT.PUT_LINE('Missing Enr    : ' || v_msg);

    DBMS_OUTPUT.PUT_LINE('--- GPA Recalculation and Session Summary ---');
    registrar_pkg.recalculate_gpa(v_stu_id, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE(
        'GPA Check      : ' ||
        NVL(TO_CHAR(v_old_gpa, '0.00'), 'NULL') || ' -> ' ||
        NVL(TO_CHAR(v_new_gpa, '0.00'), 'NULL')
    );

    registrar_pkg.print_session_summary;
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;

    DBMS_OUTPUT.PUT_LINE('--- Report Package Verification ---');
    report_pkg.student_transcript(v_stu_id);
    report_pkg.course_roster(v_course_id);
    report_pkg.department_summary('Computer Science');
    report_pkg.tuition_report(v_stu_id);
END;
/

ROLLBACK;

SELECT
    (SELECT COUNT(*) FROM enrollments)   AS enrollments_after_rollback,
    (SELECT COUNT(*) FROM registrar_log) AS log_rows_after_rollback
FROM dual;