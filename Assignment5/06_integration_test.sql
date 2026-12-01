-- ===========================================
-- SCRIPT : 06_integration_test.sql (Phase 5.1)
-- Purpose: tests P1-P15 in ONE transaction, then ROLLBACK
-- Author : Marwan Essameldin | ID: 28860
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET VERIFY OFF
VARIABLE msg VARCHAR2(400)
VARIABLE enr NUMBER
VARIABLE old_gpa NUMBER
VARIABLE new_gpa NUMBER

-- Counts before the test (used in P15)
COLUMN enr_cnt NEW_VALUE v_enr_before
COLUMN log_cnt NEW_VALUE v_log_before
SELECT (SELECT COUNT(*) FROM enrollments)  enr_cnt,
       (SELECT COUNT(*) FROM registrar_log) log_cnt FROM dual;

-- Fresh session state
EXEC registrar_pkg.reset_session

-- Prepare test conditions
UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
UPDATE courses  SET max_students = 3     WHERE course_id = 115;

PROMPT === P1: expected Enrolled
EXEC registrar_pkg.enroll_student(1010, 103, :msg)
PRINT msg
PROMPT === P2: expected Rejected: ALREADY ENROLLED
EXEC registrar_pkg.enroll_student(1001, 'CS101', :msg)
PRINT msg
PROMPT === P3: expected Rejected: GPA TOO LOW
EXEC registrar_pkg.enroll_student(1016, 'CS501', :msg)
PRINT msg
PROMPT === P4: expected Rejected: STUDENT NOT ACTIVE
EXEC registrar_pkg.enroll_student(1049, 104, :msg)
PRINT msg
PROMPT === P5: expected Rejected: COURSE FULL
EXEC registrar_pkg.enroll_student(1020, 'ENG101', :msg)
PRINT msg
PROMPT === P6: expected Rejected: COURSE NOT FOUND
EXEC registrar_pkg.enroll_student(1030, 'XX999', :msg)
PRINT msg

PROMPT === P7: expected 14 and 14
SELECT reg_util_pkg.seats_left(103) AS by_id, reg_util_pkg.seats_left('CS202') AS by_code FROM dual;

PROMPT === P8: expected Score saved: 87.5 (B)
BEGIN
  SELECT enrollment_id INTO :enr FROM enrollments WHERE student_id = 1010 AND course_id = 103;
END;
/
EXEC registrar_pkg.record_score(:enr, 87.3, :msg)
PRINT msg

PROMPT === P9: expected Rejected, score unchanged
SELECT enrollment_id, score FROM enrollments WHERE enrollment_id = 5;
EXEC registrar_pkg.record_score(5, 105, :msg)
PRINT msg
SELECT enrollment_id, score FROM enrollments WHERE enrollment_id = 5;

PROMPT === P10: expected 2.80 -> 3.05
EXEC registrar_pkg.recalculate_gpa(1010, :old_gpa, :new_gpa)
PRINT old_gpa new_gpa

PROMPT === P11: expected RWF 2,100,000 and RWF 1,500,000
SELECT reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)) AS s1001,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)) AS s1010 FROM dual;

PROMPT === P12: expected Enrolled 1, Rejected 5, Saved 1, Score rejected 1, GPA 1
EXEC registrar_pkg.print_session_summary

PROMPT === P14: private routine called from outside
-- Step 1: UNCOMMENT the block below, run it, take the PLS-00302 screenshot.
-- Step 2: comment it out again so the script runs without errors.
-- BEGIN
--   DBMS_OUTPUT.PUT_LINE(registrar_pkg.can_enroll(1010, 103));
-- END;
-- /

ROLLBACK;

PROMPT === README Q3: summary AFTER rollback, BEFORE reset_session
EXEC registrar_pkg.print_session_summary

PROMPT === P13: reset then summary: all counters 0
EXEC registrar_pkg.reset_session
EXEC registrar_pkg.print_session_summary

PROMPT === P15: after ROLLBACK
SELECT COUNT(*) AS enrollments_now, &v_enr_before AS enrollments_before FROM enrollments;
SELECT COUNT(*) AS log_rows_now, &v_log_before AS log_rows_before FROM registrar_log;
SELECT status FROM students WHERE student_id = 1049;
SELECT max_students FROM courses WHERE course_id = 115;
