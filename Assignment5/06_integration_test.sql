-- ===========================================
-- SCRIPT  : 06_integration_test.sql  (Phase 5, part 1)
-- Purpose : prove Registrar Module 2.0 follows every rule, in ONE
--           transaction that is rolled back at the end
-- Author  : Keza Edwina | ID: 28073
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET FEEDBACK ON

-- Remember the state before the test (to prove the rollback later)
COLUMN enr_before NEW_VALUE v_enr_before NOPRINT
COLUMN log_before NEW_VALUE v_log_before NOPRINT
SELECT (SELECT COUNT(*) FROM enrollments)  AS enr_before,
       (SELECT COUNT(*) FROM registrar_log) AS log_before
FROM   dual;

PROMPT === Test conditions (no COMMIT anywhere in this script) ===
BEGIN
  registrar_pkg.reset_session;
END;
/
UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
UPDATE courses  SET max_students = 3     WHERE course_id  = 115;

-- ---------- P1 ----------
DECLARE v_msg VARCHAR2(400);
BEGIN
  registrar_pkg.enroll_student(1010, 103, v_msg);
  DBMS_OUTPUT.PUT_LINE('P1  Actual: ' || v_msg);
END;
/
-- ---------- P2 ----------
DECLARE v_msg VARCHAR2(400);
BEGIN
  registrar_pkg.enroll_student(1001, 'CS101', v_msg);
  DBMS_OUTPUT.PUT_LINE('P2  Actual: ' || v_msg);
END;
/
-- ---------- P3 ----------
DECLARE v_msg VARCHAR2(400);
BEGIN
  registrar_pkg.enroll_student(1016, 'CS501', v_msg);
  DBMS_OUTPUT.PUT_LINE('P3  Actual: ' || v_msg);
END;
/
-- ---------- P4 ----------
DECLARE v_msg VARCHAR2(400);
BEGIN
  registrar_pkg.enroll_student(1049, 104, v_msg);
  DBMS_OUTPUT.PUT_LINE('P4  Actual: ' || v_msg);
END;
/
-- ---------- P5 ----------
DECLARE v_msg VARCHAR2(400);
BEGIN
  registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
  DBMS_OUTPUT.PUT_LINE('P5  Actual: ' || v_msg);
END;
/
-- ---------- P6 ----------
DECLARE v_msg VARCHAR2(400);
BEGIN
  registrar_pkg.enroll_student(1030, 'XX999', v_msg);
  DBMS_OUTPUT.PUT_LINE('P6  Actual: ' || v_msg);
END;
/
-- ---------- P7 ----------
BEGIN
  DBMS_OUTPUT.PUT_LINE('P7  Actual: seats_left(103) = ' || reg_util_pkg.seats_left(103)
                       || ' ; seats_left(''CS202'') = ' || reg_util_pkg.seats_left('CS202'));
END;
/
-- ---------- P8 (enrollment of P1 found with SQL) ----------
DECLARE
  v_msg VARCHAR2(400);
  v_enr NUMBER;
BEGIN
  SELECT enrollment_id INTO v_enr
  FROM   enrollments
  WHERE  student_id = 1010 AND course_id = 103;
  registrar_pkg.record_score(v_enr, 87.3, v_msg);
  DBMS_OUTPUT.PUT_LINE('P8  Actual (enrollment ' || v_enr || '): ' || v_msg);
END;
/
-- ---------- P9 ----------
DECLARE
  v_msg    VARCHAR2(400);
  v_before enrollments.score%TYPE;
  v_after  enrollments.score%TYPE;
BEGIN
  SELECT score INTO v_before FROM enrollments WHERE enrollment_id = 5;
  registrar_pkg.record_score(5, 105, v_msg);
  SELECT score INTO v_after  FROM enrollments WHERE enrollment_id = 5;
  DBMS_OUTPUT.PUT_LINE('P9  Actual: ' || v_msg);
  DBMS_OUTPUT.PUT_LINE('    score before = ' || NVL(TO_CHAR(v_before), 'NULL')
                       || ' ; after = ' || NVL(TO_CHAR(v_after), 'NULL'));
END;
/
-- ---------- P10 ----------
DECLARE
  v_old NUMBER;
  v_new NUMBER;
BEGIN
  registrar_pkg.recalculate_gpa(1010, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('P10 Actual: ' || TO_CHAR(v_old, 'FM0.00') || ' -> ' || TO_CHAR(v_new, 'FM0.00'));
END;
/
-- ---------- P11 ----------
SELECT reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)) AS tuition_1001,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)) AS tuition_1010
FROM   dual;

-- ---------- P12 ----------
PROMPT P12 Actual:
EXEC registrar_pkg.print_session_summary;

-- ---------- P14 (uncomment, run once for the screenshot, then comment out again) ----------
-- Expected: PLS-00302: component 'CAN_ENROLL' must be declared
-- DECLARE
--   v_result VARCHAR2(30);
-- BEGIN
--   v_result := registrar_pkg.can_enroll(1010, 103);
-- END;
-- /

-- ---------- ROLLBACK ----------
ROLLBACK;

-- ---------- P15 ----------
PROMPT P15 Actual: state after ROLLBACK
SELECT (SELECT COUNT(*) FROM enrollments)             AS enrollments_now,
       &v_enr_before                                   AS enrollments_before,
       (SELECT COUNT(*) FROM registrar_log)           AS log_rows_now,
       &v_log_before                                   AS log_rows_before,
       (SELECT COUNT(*) FROM registrar_log)
         - &v_log_before                               AS test_rows_left
FROM   dual;

SELECT student_id, status FROM students WHERE student_id = 1049;
SELECT course_id, max_students FROM courses WHERE course_id = 115;

-- ---------- README question 3: summary AFTER rollback, BEFORE reset ----------
PROMPT Session summary after ROLLBACK (before reset_session):
EXEC registrar_pkg.print_session_summary;

-- ---------- P13 ----------
PROMPT P13 Actual: after reset_session
EXEC registrar_pkg.reset_session;
EXEC registrar_pkg.print_session_summary;
