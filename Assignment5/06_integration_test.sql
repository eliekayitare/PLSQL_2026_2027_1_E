-- ===========================================================
-- Script : 06_integration_test.sql (Phase 5.1)
-- Purpose: runs tests P1-P15 in ONE transaction, then ROLLBACK
-- Author : Barahira Shimwa Organ | ID: 28993
-- ===========================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

PROMPT === Before the test ===
SELECT COUNT(*) AS enrollments_before   FROM enrollments;
SELECT COUNT(*) AS registrar_log_before FROM registrar_log;

DECLARE
  v_msg       VARCHAR2(400);
  v_enr_id    NUMBER;
  v_old_gpa   NUMBER;
  v_new_gpa   NUMBER;
  v_score_bef NUMBER;
  v_score_aft NUMBER;
BEGIN
  registrar_pkg.reset_session;   -- start counting from zero for this test

  -- ---------- test conditions ----------
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
  UPDATE courses  SET max_students = 3     WHERE course_id  = 115;
  -- My dataset names course 115 'MT301'; the official lab data calls it
  -- 'ENG101'. Renamed inside the transaction so P5 can find it by code.
  UPDATE courses  SET course_code = 'ENG101' WHERE course_id = 115;

  -- ---------- P1-P6 enrollments ----------
  registrar_pkg.enroll_student(1010, 103, v_msg);
  DBMS_OUTPUT.PUT_LINE('P1  | ' || v_msg);
  registrar_pkg.enroll_student(1001, 'CS101', v_msg);
  DBMS_OUTPUT.PUT_LINE('P2  | ' || v_msg);
  registrar_pkg.enroll_student(1016, 'CS501', v_msg);
  DBMS_OUTPUT.PUT_LINE('P3  | ' || v_msg);
  registrar_pkg.enroll_student(1049, 104, v_msg);
  DBMS_OUTPUT.PUT_LINE('P4  | ' || v_msg);
  registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
  DBMS_OUTPUT.PUT_LINE('P5  | ' || v_msg);
  registrar_pkg.enroll_student(1030, 'XX999', v_msg);
  DBMS_OUTPUT.PUT_LINE('P6  | ' || v_msg);

  -- ---------- P7 overloaded seats_left ----------
  DBMS_OUTPUT.PUT_LINE('P7  | seats_left(103) = ' || reg_util_pkg.seats_left(103)
                    || ', seats_left(''CS202'') = ' || reg_util_pkg.seats_left('CS202'));

  -- ---------- P8 score for the P1 enrollment (ID found with SQL) ----------
  SELECT enrollment_id INTO v_enr_id
    FROM enrollments WHERE student_id = 1010 AND course_id = 103;
  registrar_pkg.record_score(v_enr_id, 87.3, v_msg);
  DBMS_OUTPUT.PUT_LINE('P8  | enrollment ' || v_enr_id || ': ' || v_msg);

  -- ---------- P9 invalid score, prove it is unchanged ----------
  SELECT score INTO v_score_bef FROM enrollments WHERE enrollment_id = 5;
  registrar_pkg.record_score(5, 105, v_msg);
  SELECT score INTO v_score_aft FROM enrollments WHERE enrollment_id = 5;
  DBMS_OUTPUT.PUT_LINE('P9  | ' || v_msg || ' | score before ' || v_score_bef
                    || ', after ' || v_score_aft);

  -- ---------- P10 GPA ----------
  registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
  DBMS_OUTPUT.PUT_LINE('P10 | ' || TO_CHAR(v_old_gpa, 'FM0.00')
                    || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

  -- ---------- P11 tuition ----------
  DBMS_OUTPUT.PUT_LINE('P11 | 1001: '
    || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001))
    || ' | 1010: '
    || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));

  -- ---------- P12 / P13 ----------
  DBMS_OUTPUT.PUT_LINE('P12 |');
  registrar_pkg.print_session_summary;
  registrar_pkg.reset_session;
  DBMS_OUTPUT.PUT_LINE('P13 |');
  registrar_pkg.print_session_summary;
END;
/

PROMPT === Log rows written by the test (before ROLLBACK) ===
SELECT action, COUNT(*) AS rows_logged
  FROM registrar_log GROUP BY action ORDER BY action;

-- ---------- P14: private routine called from outside ----------
-- Uncomment, run once for the PLS-00302 screenshot, then comment again.
-- DECLARE v VARCHAR2(40);
-- BEGIN
--   v := registrar_pkg.can_enroll(1010, 103);
-- END;
-- /

-- ---------- P15: undo everything ----------
ROLLBACK;

PROMPT === After ROLLBACK ===
SELECT COUNT(*) AS enrollments_after   FROM enrollments;
SELECT COUNT(*) AS registrar_log_after FROM registrar_log;
SELECT course_code AS course_115_code  FROM courses WHERE course_id = 115;