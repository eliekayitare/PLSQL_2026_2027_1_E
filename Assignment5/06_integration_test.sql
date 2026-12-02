-- ===========================================
-- SCRIPT  : 06_integration_test.sql
-- Purpose : Phase 5.1 - integration test P1-P15 in one transaction
-- Author  : Keza Uluat Kendra | ID: 29083
-- ===========================================
SET SERVEROUTPUT ON
SET LINESIZE 200

VARIABLE v_log_before NUMBER
VARIABLE v_enr_before NUMBER

BEGIN
  SELECT COUNT(*) INTO :v_log_before FROM registrar_log;
  SELECT COUNT(*) INTO :v_enr_before FROM enrollments;
END;
/

PRINT v_enr_before
PRINT v_log_before

PROMPT ===== Test setup =====
UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
UPDATE courses  SET max_students = 3     WHERE course_id  = 115;

PROMPT ===== P1 - P6 enroll_student =====
DECLARE
  v_msg VARCHAR2(400);
BEGIN
  registrar_pkg.enroll_student(1010, 103, v_msg);
  DBMS_OUTPUT.PUT_LINE('P1 : ' || v_msg);
  registrar_pkg.enroll_student(1001, 'CS101', v_msg);
  DBMS_OUTPUT.PUT_LINE('P2 : ' || v_msg);
  registrar_pkg.enroll_student(1016, 'CS501', v_msg);
  DBMS_OUTPUT.PUT_LINE('P3 : ' || v_msg);
  registrar_pkg.enroll_student(1049, 104, v_msg);
  DBMS_OUTPUT.PUT_LINE('P4 : ' || v_msg);
  registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
  DBMS_OUTPUT.PUT_LINE('P5 : ' || v_msg);
  registrar_pkg.enroll_student(1030, 'XX999', v_msg);
  DBMS_OUTPUT.PUT_LINE('P6 : ' || v_msg);
END;
/

PROMPT ===== P7 seats_left by ID and by code =====
SELECT reg_util_pkg.seats_left(103)     AS seats_by_id,
       reg_util_pkg.seats_left('CS202') AS seats_by_code
FROM dual;

PROMPT ===== P8 - P10 record_score and recalculate_gpa =====
DECLARE
  v_msg     VARCHAR2(400);
  v_enr_id  enrollments.enrollment_id%TYPE;
  v_old_gpa NUMBER;
  v_new_gpa NUMBER;
  v_score   enrollments.score%TYPE;
BEGIN
  SELECT MAX(enrollment_id) INTO v_enr_id
  FROM enrollments
  WHERE student_id = 1010 AND course_id = 103;

  registrar_pkg.record_score(v_enr_id, 87.3, v_msg);
  DBMS_OUTPUT.PUT_LINE('P8 : enrollment ' || v_enr_id || ' -> ' || v_msg);

  SELECT score INTO v_score FROM enrollments WHERE enrollment_id = 5;
  registrar_pkg.record_score(5, 105, v_msg);
  DBMS_OUTPUT.PUT_LINE('P9 : ' || v_msg);
  DBMS_OUTPUT.PUT_LINE('     score before: ' || NVL(TO_CHAR(v_score), 'NULL'));
  SELECT score INTO v_score FROM enrollments WHERE enrollment_id = 5;
  DBMS_OUTPUT.PUT_LINE('     score after : ' || NVL(TO_CHAR(v_score), 'NULL'));

  registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
  DBMS_OUTPUT.PUT_LINE('P10: ' || TO_CHAR(v_old_gpa, 'FM0.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));
END;
/

PROMPT ===== P11 tuition_for_student =====
SELECT reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)) AS tuition_1001,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)) AS tuition_1010
FROM dual;

PROMPT ===== P12 print_session_summary =====
EXEC registrar_pkg.print_session_summary

PROMPT ===== P14 private can_enroll called from outside (uncomment, screenshot PLS-00302, comment again) =====
-- BEGIN
--   DBMS_OUTPUT.PUT_LINE(registrar_pkg.can_enroll(1010, 103));
-- END;
-- /

PROMPT ===== ROLLBACK =====
ROLLBACK;

PROMPT ===== README question 3: summary after ROLLBACK, before reset =====
EXEC registrar_pkg.print_session_summary

PROMPT ===== P13 reset_session, then print_session_summary =====
BEGIN
  registrar_pkg.reset_session;
  registrar_pkg.print_session_summary;
END;
/

PROMPT ===== P15 database is back to its original state =====
SELECT COUNT(*) AS enrollments_now,
       :v_enr_before AS enrollments_before
FROM enrollments;

SELECT COUNT(*) AS log_rows_now,
       :v_log_before AS log_rows_before,
       COUNT(*) - :v_log_before AS test_rows_left
FROM registrar_log;

SELECT student_id, status FROM students WHERE student_id = 1049;
SELECT course_id, max_students FROM courses WHERE course_id = 115;
