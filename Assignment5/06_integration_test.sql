-- ===========================================
-- SCRIPT  : 06_integration_test.sql
-- Phase   : 5 - Integration test (tests P1 to P15)
-- Purpose : run every test in one transaction, then ROLLBACK
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================

SET SERVEROUTPUT ON
SET LINESIZE 200

VARIABLE v_enr_before NUMBER
VARIABLE v_log_before NUMBER

-- Row counts before the transaction starts
BEGIN
  SELECT COUNT(*) INTO :v_enr_before FROM enrollments;
  SELECT COUNT(*) INTO :v_log_before FROM registrar_log;
  DBMS_OUTPUT.PUT_LINE('Enrollments before: ' || :v_enr_before);
  DBMS_OUTPUT.PUT_LINE('Log rows before   : ' || :v_log_before);
END;
/

-- Test conditions (still the same transaction as the tests)
UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
UPDATE courses  SET max_students = 3     WHERE course_id  = 115;

-- P1 to P13 (P13 is run after the ROLLBACK, see below)
DECLARE
  v_msg        VARCHAR2(400);
  v_enroll_id  NUMBER;
  v_old_gpa    NUMBER;
  v_new_gpa    NUMBER;
  v_score_5    NUMBER;
  v_score_after NUMBER;
BEGIN
  registrar_pkg.enroll_student(1010, 103, v_msg);
  DBMS_OUTPUT.PUT_LINE('P1  Actual: ' || v_msg);

  registrar_pkg.enroll_student(1001, 'CS101', v_msg);
  DBMS_OUTPUT.PUT_LINE('P2  Actual: ' || v_msg);

  registrar_pkg.enroll_student(1016, 'CS501', v_msg);
  DBMS_OUTPUT.PUT_LINE('P3  Actual: ' || v_msg);

  registrar_pkg.enroll_student(1049, 104, v_msg);
  DBMS_OUTPUT.PUT_LINE('P4  Actual: ' || v_msg);

  registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
  DBMS_OUTPUT.PUT_LINE('P5  Actual: ' || v_msg);

  registrar_pkg.enroll_student(1030, 'XX999', v_msg);
  DBMS_OUTPUT.PUT_LINE('P6  Actual: ' || v_msg);

  DBMS_OUTPUT.PUT_LINE('P7  Actual: seats_left(103) = '
                       || reg_util_pkg.seats_left(103)
                       || ' and seats_left(''CS202'') = '
                       || reg_util_pkg.seats_left('CS202'));

  -- Find the enrollment created in P1 with SQL
  SELECT MAX(enrollment_id)
  INTO   v_enroll_id
  FROM   enrollments
  WHERE  student_id = 1010
  AND    course_id  = 103;

  registrar_pkg.record_score(v_enroll_id, 87.3, v_msg);
  DBMS_OUTPUT.PUT_LINE('P8  Actual: ' || v_msg);

  SELECT MAX(score) INTO v_score_5 FROM enrollments WHERE enrollment_id = 5;
  registrar_pkg.record_score(5, 105, v_msg);
  SELECT MAX(score) INTO v_score_after FROM enrollments WHERE enrollment_id = 5;
  DBMS_OUTPUT.PUT_LINE('P9  Actual: ' || v_msg
                       || ' | score before = ' || v_score_5
                       || ', after = ' || v_score_after);

  registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
  DBMS_OUTPUT.PUT_LINE('P10 Actual: ' || TO_CHAR(v_old_gpa, 'FM0.00')
                       || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

  DBMS_OUTPUT.PUT_LINE('P11 Actual: '
                       || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001))
                       || ' and '
                       || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));

  DBMS_OUTPUT.PUT_LINE('P12 Actual:');
  registrar_pkg.print_session_summary;
END;
/

-- P14: private routine called from outside the package.
-- Uncomment to produce the PLS-00302 error for the screenshot,
-- then comment it out again.
-- BEGIN
-- DBMS_OUTPUT.PUT_LINE(registrar_pkg.can_enroll(1010, 103));
-- END;
-- /

-- End of the transaction
ROLLBACK;

-- P15: proof after the ROLLBACK
SELECT :v_enr_before AS enrollments_before,
       COUNT(*)      AS enrollments_after
FROM   enrollments;

SELECT :v_log_before AS log_rows_before,
       COUNT(*)      AS log_rows_after
FROM   registrar_log;

-- README question 3: counters after the ROLLBACK, before reset_session
BEGIN
  DBMS_OUTPUT.PUT_LINE('Summary after ROLLBACK (before reset_session):');
  registrar_pkg.print_session_summary;
END;
/

-- P13: reset_session, then print_session_summary
BEGIN
  registrar_pkg.reset_session;
  DBMS_OUTPUT.PUT_LINE('P13 Actual:');
  registrar_pkg.print_session_summary;
END;
/
