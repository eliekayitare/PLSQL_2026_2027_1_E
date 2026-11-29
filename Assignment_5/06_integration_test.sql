-- =====================================================================
-- INSY 8311 - Assignment 5 : Registrar Module 2.0
-- Script  : 06_integration_test.sql   (Phase 5.1)
-- Purpose : Registration Day test of the four packages. Steps 1-4 run in
--           ONE transaction that ends with ROLLBACK, so the test can be
--           repeated with the same results.
-- Author  : SINGIZWA Benitha | ID: 27908
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- =====================================================================
-- PART 1: test conditions, P1-P12, then ROLLBACK
-- =====================================================================
DECLARE
  v_msg         VARCHAR2(200);
  v_base_log_id NUMBER;                       -- highest log_id before the test
  v_enr_id      enrollments.enrollment_id%TYPE;
  v_old_gpa     students.gpa%TYPE;
  v_new_gpa     students.gpa%TYPE;
  v_seats_id    NUMBER;
  v_seats_code  NUMBER;
  v_count       NUMBER;
  v_text        VARCHAR2(100);
BEGIN
  -- start from clean counters so the summary only shows this test
  registrar_pkg.reset_session;

  -- remember where the log stands, to count only the rows of this run
  SELECT NVL(MAX(log_id), 0) INTO v_base_log_id FROM registrar_log;

  ------------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('STEP 1 - Test conditions (same transaction)');
  ------------------------------------------------------------------
  UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
  UPDATE courses  SET max_students = 3     WHERE course_id  = 115;
  DBMS_OUTPUT.PUT_LINE('  Student 1049 -> Suspended; course 115 max_students -> 3');

  ------------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('STEP 2 - Enrollments (P1 to P6): both overloads');
  ------------------------------------------------------------------
  registrar_pkg.enroll_student(1010, 103, v_msg);                  -- by ID
  DBMS_OUTPUT.PUT_LINE('  P1 : enroll_student(1010, 103)       -> ' || v_msg);

  registrar_pkg.enroll_student(1001, 'CS101', v_msg);              -- by code
  DBMS_OUTPUT.PUT_LINE('  P2 : enroll_student(1001, ''CS101'')   -> ' || v_msg);

  registrar_pkg.enroll_student(1016, 'CS501', v_msg);
  DBMS_OUTPUT.PUT_LINE('  P3 : enroll_student(1016, ''CS501'')   -> ' || v_msg);

  registrar_pkg.enroll_student(1049, 104, v_msg);
  DBMS_OUTPUT.PUT_LINE('  P4 : enroll_student(1049, 104)       -> ' || v_msg);

  registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
  DBMS_OUTPUT.PUT_LINE('  P5 : enroll_student(1020, ''ENG101'')  -> ' || v_msg);

  registrar_pkg.enroll_student(1030, 'XX999', v_msg);
  DBMS_OUTPUT.PUT_LINE('  P6 : enroll_student(1030, ''XX999'')   -> ' || v_msg);

  ------------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('STEP 3 - seats_left, both versions (P7)');
  ------------------------------------------------------------------
  v_seats_id   := reg_util_pkg.seats_left(103);
  v_seats_code := reg_util_pkg.seats_left('CS202');
  DBMS_OUTPUT.PUT_LINE('  P7 : seats_left(103) = ' || v_seats_id
                       || ' | seats_left(''CS202'') = ' || v_seats_code
                       || CASE WHEN v_seats_id = v_seats_code THEN '  (equal)'
                               ELSE '  (DIFFERENT!)' END);

  ------------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('STEP 4 - Scores (P8, P9)');
  ------------------------------------------------------------------
  -- the new enrollment of student 1010 in course 103 (found with SQL)
  SELECT enrollment_id
  INTO   v_enr_id
  FROM   enrollments
  WHERE  student_id = 1010
  AND    course_id  = 103;

  registrar_pkg.record_score(v_enr_id, 87.3, v_msg);
  DBMS_OUTPUT.PUT_LINE('  P8 : record_score(' || v_enr_id || ', 87.3) -> ' || v_msg);

  registrar_pkg.record_score(5, 105, v_msg);
  DBMS_OUTPUT.PUT_LINE('  P9 : record_score(5, 105)            -> ' || v_msg);

  ------------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('STEP 5 - GPA (P10)');
  ------------------------------------------------------------------
  registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
  DBMS_OUTPUT.PUT_LINE('  P10: recalculate_gpa(1010)           -> '
                       || TO_CHAR(v_old_gpa, 'FM0.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));

  ------------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('STEP 6 - Tuition (P11)');
  ------------------------------------------------------------------
  v_text := reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001));
  DBMS_OUTPUT.PUT_LINE('  P11: tuition_for_student(1001)       -> ' || v_text);
  v_text := reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010));
  DBMS_OUTPUT.PUT_LINE('  P11: tuition_for_student(1010)       -> ' || v_text);

  ------------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('STEP 7 - Reports (agree with the Phase 0 queries)');
  ------------------------------------------------------------------
  report_pkg.student_transcript(1010);
  report_pkg.course_report('Computer Science');

  ------------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('STEP 8 - Session summary (P12) and log rows of this run');
  ------------------------------------------------------------------
  registrar_pkg.print_session_summary;

  FOR l IN (SELECT action, COUNT(*) AS cnt
            FROM   registrar_log
            WHERE  log_id > v_base_log_id
            GROUP  BY action
            ORDER  BY action)
  LOOP
    DBMS_OUTPUT.PUT_LINE('    log ' || RPAD(l.action, 16) || l.cnt);
  END LOOP;

  SELECT COUNT(*) INTO v_count FROM enrollments;
  DBMS_OUTPUT.PUT_LINE('  Enrollments before ROLLBACK: ' || v_count || ' (75 + 1 new)');

  ------------------------------------------------------------------
  DBMS_OUTPUT.PUT_LINE('STEP 9 - ROLLBACK');
  ------------------------------------------------------------------
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('  ROLLBACK done.');

  SELECT COUNT(*) INTO v_count FROM enrollments;
  DBMS_OUTPUT.PUT_LINE('  P15: enrollments after ROLLBACK : ' || v_count || ' (expected 75)');
  SELECT COUNT(*) INTO v_count FROM registrar_log WHERE log_id > v_base_log_id;
  DBMS_OUTPUT.PUT_LINE('  P15: log rows from the test     : ' || v_count || ' (expected 0)');
END;
/

-- ---------------------------------------------------------------------
-- P15: proof with plain SQL that everything is back (after ROLLBACK)
-- ---------------------------------------------------------------------
SELECT (SELECT COUNT(*) FROM enrollments)                          AS enrollments_rows,
       (SELECT max_students FROM courses  WHERE course_id  = 115)  AS course_115_capacity,
       (SELECT status       FROM students WHERE student_id = 1049) AS student_1049_status,
       (SELECT gpa          FROM students WHERE student_id = 1010) AS student_1010_gpa,
       (SELECT COUNT(*)     FROM registrar_log)                    AS log_rows_total
FROM   dual;

-- =====================================================================
-- PART 2: README question 3 - summary AFTER the ROLLBACK, BEFORE reset
-- =====================================================================
BEGIN
  DBMS_OUTPUT.PUT_LINE('Summary after ROLLBACK (before reset_session):');
  registrar_pkg.print_session_summary;
END;
/

-- =====================================================================
-- PART 3: P13 - reset_session, then print_session_summary
-- =====================================================================
BEGIN
  registrar_pkg.reset_session;
  DBMS_OUTPUT.PUT_LINE('P13: after reset_session:');
  registrar_pkg.print_session_summary;
END;
/

-- =====================================================================
-- PART 4: P14 - a private routine cannot be called from outside
-- =====================================================================

-- (a) static call: compilation error PLS-00302 (keep commented out)
-- DECLARE
--   v_result VARCHAR2(30);
-- BEGIN
--   v_result := registrar_pkg.can_enroll(1010, 103);
--   DBMS_OUTPUT.PUT_LINE(v_result);
-- END;
-- /

-- (b) same call compiled at run time: the error is caught and printed
BEGIN
  EXECUTE IMMEDIATE
    'DECLARE v_result VARCHAR2(30); '
    || 'BEGIN v_result := registrar_pkg.can_enroll(1010, 103); END;';
  DBMS_OUTPUT.PUT_LINE('P14: unexpected - the call compiled!');
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('P14: call from outside registrar_pkg.can_enroll(1010, 103) failed:');
    DBMS_OUTPUT.PUT_LINE('     ' || SQLERRM);
END;
/
