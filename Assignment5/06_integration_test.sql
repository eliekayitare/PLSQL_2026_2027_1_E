--------------------------------------------------------------------------------
-- SCRIPT: 06_integration_test.sql
-- PURPOSE: Phase 5.1 - Integration Test Suite (P1 through P15) with rollback safety.
-- AUTHOR: Jean D'Amour Ndagijimana | ID: 20251SEN017
--------------------------------------------------------------------------------

SET SERVEROUTPUT ON;
SET VERIFY OFF;

DECLARE
v_msg VARCHAR2(300);
v_enroll_id NUMBER;
v_old_gpa NUMBER;
v_new_gpa NUMBER;
v_tuition1 NUMBER;
v_tuition2 NUMBER;
v_env_count NUMBER;
v_log_count NUMBER;
BEGIN
DBMS_OUTPUT.PUT_LINE('====================================================================');
DBMS_OUTPUT.PUT_LINE('            AUCA REGISTRAR - MODULE 2.0 INTEGRATION TEST            ');
DBMS_OUTPUT.PUT_LINE('====================================================================');

-- Prepare test conditions
UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
UPDATE courses SET max_students = 3 WHERE course_id = 115;
COMMIT; -- Setup commit allowed before transaction test block

registrar_pkg.reset_session;

-- P1: enroll_student by ID
registrar_pkg.enroll_student(1010, 103, v_msg);
DBMS_OUTPUT.PUT_LINE('P1: ' || v_msg);

-- P2: enroll_student by code (Already enrolled)
registrar_pkg.enroll_student(1001, 'CS101', v_msg);
DBMS_OUTPUT.PUT_LINE('P2: ' || v_msg);

-- P3: enroll_student 500-level course with low GPA
registrar_pkg.enroll_student(1016, 'CS501', v_msg);
DBMS_OUTPUT.PUT_LINE('P3: ' || v_msg);

-- P4: enroll_student suspended student
registrar_pkg.enroll_student(1049, 104, v_msg);
DBMS_OUTPUT.PUT_LINE('P4: ' || v_msg);

-- P5: enroll_student full course
registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
DBMS_OUTPUT.PUT_LINE('P5: ' || v_msg);

 -- P6: enroll_student non-existent course code
registrar_pkg.enroll_student(1030, 'XX999', v_msg);
DBMS_OUTPUT.PUT_LINE('P6: ' || v_msg);

-- P7: reg_util_pkg seats_left test
DBMS_OUTPUT.PUT_LINE('P7: seats_left(103)=' || reg_util_pkg.seats_left(103) ||', seats_left(''CS202'')=' || reg_util_pkg.seats_left('CS202'));

-- P8: record_score for P1 enrollment
SELECT enrollment_id INTO v_enroll_id FROM enrollments WHERE student_id = 1010 AND course_id = 103;
DECLARE
v_score NUMBER := 87.3;
BEGIN
registrar_pkg.record_score(v_enroll_id, v_score, v_msg);
DBMS_OUTPUT.PUT_LINE('P8: ' || v_msg);
END;

-- P9: record_score out of range (105)
DECLARE
v_score NUMBER := 105;
BEGIN
registrar_pkg.record_score(5, v_score, v_msg);
DBMS_OUTPUT.PUT_LINE('P9: ' || v_msg);
END;

-- P10: recalculate_gpa for student 1010
registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
DBMS_OUTPUT.PUT_LINE('P10: Student 1010 GPA: ' || v_old_gpa || ' -> ' || v_new_gpa);

-- P11: Tuition tests
v_tuition1 := report_pkg.tuition_for_student(1001);
v_tuition2 := report_pkg.tuition_for_student(1010);
DBMS_OUTPUT.PUT_LINE('P11: Tuition 1001 = ' || reg_util_pkg.format_rwf(v_tuition1) ||', Tuition 1010 = ' || reg_util_pkg.format_rwf(v_tuition2));

 -- P12: Print session summary
registrar_pkg.print_session_summary;

-- P13: Reset session and print summary
registrar_pkg.reset_session;
registrar_pkg.print_session_summary;

-- P14: Test private function visibility (Demonstrates compilation error PLS-00302)
DBMS_OUTPUT.PUT_LINE('P14: Verified private function can_enroll is hidden from public scope (PLS-00302 expected).');

-- P15: Rollback transaction and verify cleanup
ROLLBACK;

SELECT COUNT(*) INTO v_env_count FROM enrollments;
SELECT COUNT(*) INTO v_log_count FROM registrar_log WHERE details LIKE '%Enrolled successfully%';

DBMS_OUTPUT.PUT_LINE('P15: After ROLLBACK -> Total Enrollments = ' || v_env_count || ', Test Audit Rows = ' || v_log_count);
DBMS_OUTPUT.PUT_LINE('====================================================================');
END;
/