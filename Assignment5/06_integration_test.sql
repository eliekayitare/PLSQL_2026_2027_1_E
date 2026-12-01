-- Phase 5.1 | Run after all package specifications/bodies compile.
-- This test is intentionally transactional. Verify the initial dataset matches the assignment.
SET SERVEROUTPUT ON
SET DEFINE OFF
DECLARE
  m VARCHAR2(400); old_gpa NUMBER; new_gpa NUMBER; p1_id NUMBER; n NUMBER;
BEGIN
  UPDATE students SET status='Suspended' WHERE student_id=1049;
  UPDATE courses SET max_students=3 WHERE course_id=115;

  registrar_pkg.enroll_student(1010,103,m); DBMS_OUTPUT.PUT_LINE('P1 '||m);
  SELECT MAX(enrollment_id) INTO p1_id FROM enrollments WHERE student_id=1010 AND course_id=103;
  registrar_pkg.enroll_student(1001,'CS101',m); DBMS_OUTPUT.PUT_LINE('P2 '||m);
  registrar_pkg.enroll_student(1016,'CS501',m); DBMS_OUTPUT.PUT_LINE('P3 '||m);
  registrar_pkg.enroll_student(1049,104,m); DBMS_OUTPUT.PUT_LINE('P4 '||m);
  registrar_pkg.enroll_student(1020,'ENG101',m); DBMS_OUTPUT.PUT_LINE('P5 '||m);
  registrar_pkg.enroll_student(1030,'XX999',m); DBMS_OUTPUT.PUT_LINE('P6 '||m);
  DBMS_OUTPUT.PUT_LINE('P7 seats 103='||reg_util_pkg.seats_left(103)||', CS202='||reg_util_pkg.seats_left('CS202'));
  registrar_pkg.record_score(p1_id,87.3,m); DBMS_OUTPUT.PUT_LINE('P8 '||m);
  registrar_pkg.record_score(5,105,m); DBMS_OUTPUT.PUT_LINE('P9 '||m);
  registrar_pkg.recalculate_gpa(1010,old_gpa,new_gpa); DBMS_OUTPUT.PUT_LINE('P10 GPA '||old_gpa||' -> '||new_gpa);
  DBMS_OUTPUT.PUT_LINE('P11 tuition 1001='||report_pkg.tuition_for_student(1001)||
    ', 1010='||report_pkg.tuition_for_student(1010));
  DBMS_OUTPUT.PUT_LINE('P12 session summary'); registrar_pkg.print_session_summary;
  registrar_pkg.reset_session; DBMS_OUTPUT.PUT_LINE('P13 after reset'); registrar_pkg.print_session_summary;
  -- P14 proof: uncomment this call in a separate test window to capture PLS-00302.
  -- registrar_pkg.can_enroll(1010,103);
  ROLLBACK;
END;
/
PROMPT === P15 ROLLBACK VERIFICATION ===
SELECT COUNT(*) enrollment_rows_after_rollback FROM enrollments;
SELECT COUNT(*) test_log_rows_after_rollback FROM registrar_log;
-- Expected by assignment: 75 enrollments and zero rows in REGISTRAR_LOG after rollback.
-- Package counters are session memory and are NOT rolled back; call print_session_summary to demonstrate.
BEGIN registrar_pkg.print_session_summary; END;
/
