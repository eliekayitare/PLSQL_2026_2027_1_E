-- =========================================================================
-- SCRIPT: 06_integration_test.sql
-- Phase 5.1: Full Integration Test (P1 to P15) in a Single Transaction
-- Author: Patrick NIYONKURU | ID: 20251SEN018
-- =========================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

DECLARE
v_msg VARCHAR2(200);
v_old_gpa NUMBER;
v_new_gpa NUMBER;
v_p1_enr_id  NUMBER;
v_enr_cnt    NUMBER;
v_log_cnt    NUMBER;
BEGIN
-- Prepare test conditions in current transaction
UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
UPDATE courses  SET max_students = 3     WHERE course_id = 115;

-- P1: enroll_student(1010, 103)
registrar_pkg.enroll_student(1010, 103, v_msg);
DBMS_OUTPUT.PUT_LINE('P1 : ' || v_msg);

-- P2: enroll_student(1001, 'CS101')
registrar_pkg.enroll_student(1001, 'CS101', v_msg);
DBMS_OUTPUT.PUT_LINE('P2 : ' || v_msg);
-- P3: enroll_student(1016, 'CS501')
registrar_pkg.enroll_student(1016, 'CS501', v_msg);
DBMS_OUTPUT.PUT_LINE('P3 : ' || v_msg);
-- P4: enroll_student(1049, 104)
registrar_pkg.enroll_student(1049, 104, v_msg);
DBMS_OUTPUT.PUT_LINE('P4 : ' || v_msg);
-- P5: enroll_student(1020, 'ENG101')
registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
DBMS_OUTPUT.PUT_LINE('P5 : ' || v_msg);
-- P6: enroll_student(1030, 'XX999')
registrar_pkg.enroll_student(1030, 'XX999', v_msg);
DBMS_OUTPUT.PUT_LINE('P6 : ' || v_msg);
-- P7: seats_left(103) and seats_left('CS202')
DBMS_OUTPUT.PUT_LINE('P7 : ID 103 = ' || reg_util_pkg.seats_left(103) ||', Code CS202 = ' || reg_util_pkg.seats_left('CS202'));
-- P8: record_score(P1 enrollment, 87.3)
SELECT enrollment_id INTO v_p1_enr_id FROM enrollments WHERE student_id = 1010 AND course_id = 103;
registrar_pkg.record_score(v_p1_enr_id, 87.3, v_msg);
DBMS_OUTPUT.PUT_LINE('P8 : ' || v_msg);
-- P9: record_score(5, 105)
registrar_pkg.record_score(5, 105, v_msg);
DBMS_OUTPUT.PUT_LINE('P9 : ' || v_msg);

-- P10: recalculate_gpa(1010)
registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
DBMS_OUTPUT.PUT_LINE('P10: ' || TO_CHAR(v_old_gpa, '0.00') || ' -> ' || TO_CHAR(v_new_gpa, '0.00'));
-- P11: tuition_for_student(1001) and (1010)
DBMS_OUTPUT.PUT_LINE('P11: 1001 = ' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)) ||', 1010 = ' || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));
-- P12: print_session_summary
DBMS_OUTPUT.PUT_LINE('P12:');
registrar_pkg.print_session_summary;
-- P13: reset_session, then print_session_summary
registrar_pkg.reset_session;
 DBMS_OUTPUT.PUT_LINE('P13 (After reset_session):');
registrar_pkg.print_session_summary;
-- P14: Attempt to call private routine (uncomment to capture PLS-00302 screenshot, then keep commented)
 -- v_msg := registrar_pkg.can_enroll(1010, 103);
-- P15: ROLLBACK and verify clean database state
ROLLBACK;
SELECT COUNT(*) INTO v_enr_cnt FROM enrollments;
SELECT COUNT(*) INTO v_log_cnt FROM registrar_log;
    DBMS_OUTPUT.PUT_LINE('P15: Enrollments = ' || v_enr_cnt || ', Registrar Log rows = ' || v_log_cnt);
END;
/