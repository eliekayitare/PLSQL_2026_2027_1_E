-- ============================================================================
-- SCRIPT: 06_integration_test.sql
-- Purpose: End-to-end verification across reg_constants_pkg, reg_util_pkg,
--          registrar_pkg, and report_pkg inside a rollback transaction
-- Author : Izere Umwali Christa | ID: 28285
-- ============================================================================

-- ==================== 5.1. End-to-end routine and report tests ====================
SET SERVEROUTPUT ON;
SET DEFINE OFF;

DECLARE
    v_msg     VARCHAR2(400);
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Enrollment Tests (ID and Course Code overloads) ---');
    registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE('Enroll (1010, 103)     : ' || v_msg);

    registrar_pkg.enroll_student(1010, 'CS202', v_msg);
    DBMS_OUTPUT.PUT_LINE('Enroll (1010, CS202)   : ' || v_msg);

    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    DBMS_OUTPUT.PUT_LINE('Enroll (1016, CS501)   : ' || v_msg);

    registrar_pkg.enroll_student(9999, 101, v_msg);
    DBMS_OUTPUT.PUT_LINE('Enroll (9999, 101)     : ' || v_msg);

    DBMS_OUTPUT.PUT_LINE('--- Score Recording Tests ---');
    registrar_pkg.record_score(1, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('Score 87.3 on enr 1    : ' || v_msg);

    registrar_pkg.record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('Score 105 on enr 5     : ' || v_msg);

    registrar_pkg.record_score(9999, 80, v_msg);
    DBMS_OUTPUT.PUT_LINE('Score 80 on enr 9999   : ' || v_msg);

    DBMS_OUTPUT.PUT_LINE('--- GPA Recalculation and Session Summary ---');
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('GPA 1010               : ' || NVL(TO_CHAR(v_old_gpa, '0.00'), 'NULL') || ' -> ' || NVL(TO_CHAR(v_new_gpa, '0.00'), 'NULL'));

    registrar_pkg.print_session_summary;
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
END;
/

BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Report Package Verification ---');
    report_pkg.student_transcript(1001);
    report_pkg.course_roster(101);
    report_pkg.department_summary('Computer Science');
    report_pkg.tuition_report(1001);
END;
/

ROLLBACK;

SELECT
    (SELECT COUNT(*) FROM enrollments) AS enrollments_after_rollback,
    (SELECT COUNT(*) FROM registrar_log) AS log_rows_after_rollback
FROM dual;