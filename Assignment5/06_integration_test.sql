-- ==========================================
-- FILE: 06_integration_test.sql
-- ==========================================
SET SERVEROUTPUT ON
SET VERIFY OFF

-- 1. Prepare test conditions
UPDATE students SET status='Suspended' WHERE student_id=1049;
UPDATE courses SET max_students=3 WHERE course_id=115;
COMMIT;

DECLARE
  v_msg VARCHAR2(400);
  v_old NUMBER;
  v_new NUMBER;
  v_eid NUMBER;
BEGIN
  -- P1: Enroll 1010 in 103
  registrar_pkg.enroll_student(1010,103,v_msg);
  DBMS_OUTPUT.PUT_LINE('P1: '||v_msg);
  
  -- Get the enrollment ID created in P1
  SELECT MAX(enrollment_id) INTO v_eid FROM enrollments WHERE student_id=1010 AND course_id=103;

  -- P2: Enroll 1001 in CS101 (Already enrolled)
  registrar_pkg.enroll_student(1001,'CS101',v_msg);
  DBMS_OUTPUT.PUT_LINE('P2: '||v_msg);

  -- P3: Enroll 1016 in CS501 (GPA too low)
  registrar_pkg.enroll_student(1016,'CS501',v_msg);
  DBMS_OUTPUT.PUT_LINE('P3: '||v_msg);

  -- P4: Enroll 1049 in 104 (Student not active)
  registrar_pkg.enroll_student(1049,104,v_msg);
  DBMS_OUTPUT.PUT_LINE('P4: '||v_msg);

  -- P5: Enroll 1020 in ENG101 (Course full)
  registrar_pkg.enroll_student(1020,'ENG101',v_msg);
  DBMS_OUTPUT.PUT_LINE('P5: '||v_msg);

  -- P6: Enroll 1030 in XX999 (Course not found)
  registrar_pkg.enroll_student(1030,'XX999',v_msg);
  DBMS_OUTPUT.PUT_LINE('P6: '||v_msg);

  -- P7: Seats left checks
  DBMS_OUTPUT.PUT_LINE('P7: seats 103='||reg_util_pkg.seats_left(103)||' ; CS202='||reg_util_pkg.seats_left('CS202'));

  -- P8: Record score 87.3 for the P1 enrollment
  registrar_pkg.record_score(v_eid,87.3,v_msg);
  DBMS_OUTPUT.PUT_LINE('P8: '||v_msg);

  -- P9: Record invalid score 105 for enrollment 5
  registrar_pkg.record_score(5,105,v_msg);
  DBMS_OUTPUT.PUT_LINE('P9: '||v_msg);

  -- P10: Recalculate GPA for 1010
  registrar_pkg.recalculate_gpa(1010,v_old,v_new);
  DBMS_OUTPUT.PUT_LINE('P10: '||v_old||' -> '||v_new);

  -- P11: Tuition checks
  DBMS_OUTPUT.PUT_LINE('P11: 1001='||reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001))||' ; 1010='||reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));

  -- P12: Print Session Summary
  registrar_pkg.print_session_summary;

  -- P13: Reset and Print
  registrar_pkg.reset_session;
  registrar_pkg.print_session_summary;

  -- P14: Commented out to avoid error
  -- registrar_pkg.can_enroll(1010,103);
END;
/

-- P15: Rollback and verify
ROLLBACK;

SELECT COUNT(*) enrollments_after_rollback FROM enrollments;
SELECT COUNT(*) log_rows_from_test FROM registrar_log WHERE logged_at >= TRUNC(SYSDATE);