-- ==========================================
-- Assignment 5
-- Integration Testing Script
-- Author : CYUSA Salim  ID: 29677
-- ==========================================
SET SERVEROUTPUT ON;
PROMPT ===================================
PROMPT STARTING INTEGRATION TEST
PROMPT ===================================
--------------------------------------------------
-- TEST 1 : Utility Functions
--------------------------------------------------
PROMPT
PROMPT TEST 1 : Utility Functions
SELECT
    reg_util_pkg.letter_grade(95) AS grade_a,
    reg_util_pkg.letter_grade(82) AS grade_b,
    reg_util_pkg.letter_grade(74) AS grade_c,
    reg_util_pkg.letter_grade(61) AS grade_d
FROM dual;
SELECT
    reg_util_pkg.round_score(87.3)
FROM dual;
SELECT
    reg_util_pkg.format_rwf(1500000)
FROM dual;
--------------------------------------------------
-- TEST 2 : Function Overloading
--------------------------------------------------
PROMPT
PROMPT TEST 2 : Function Overloading
SELECT
    reg_util_pkg.letter_grade(85)
FROM dual;
--------------------------------------------------
-- TEST 3 : Session Reset
--------------------------------------------------
PROMPT
PROMPT TEST 3 : Session Reset
EXEC registrar_pkg.reset_session;
--------------------------------------------------
-- TEST 4 : Enrollment Procedure
--------------------------------------------------
PROMPT
PROMPT TEST 4 : Enrollment Procedure
EXEC registrar_pkg.enroll_student(1,1);
--------------------------------------------------
-- TEST 5 : Duplicate Enrollment Check
--------------------------------------------------
PROMPT
PROMPT TEST 5 : Duplicate Enrollment
EXEC registrar_pkg.enroll_student(1001,101);
--------------------------------------------------
-- TEST 6 : Overloaded Enrollment
--------------------------------------------------
PROMPT
PROMPT TEST 6 : Overloaded Enrollment
EXEC registrar_pkg.enroll_student(
'student1@auca.ac.rw',
'CS101'
);
--------------------------------------------------
-- TEST 7 : Record Score
--------------------------------------------------
PROMPT
PROMPT TEST 7 : Record Score
BEGIN
 registrar_pkg.record_score(1,85);
END;
/
--------------------------------------------------
-- TEST 8 : GPA Recalculation
--------------------------------------------------
PROMPT
PROMPT TEST 8 : GPA Calculation
EXEC registrar_pkg.recalculate_gpa(1);
--------------------------------------------------
-- TEST 9 : Session Counters
--------------------------------------------------
PROMPT
PROMPT TEST 9 : Session Summary
EXEC registrar_pkg.print_session_summary;
--------------------------------------------------
-- TEST 10 : Transcript Report
--------------------------------------------------
PROMPT
PROMPT TEST 10 : Transcript
EXEC report_pkg.student_transcript(1);
--------------------------------------------------
-- TEST 11 : Course Report
--------------------------------------------------
PROMPT
PROMPT TEST 11 : Course Enrollment
EXEC report_pkg.course_enrollment_report(1);
--------------------------------------------------
-- TEST 12 : Dean List
--------------------------------------------------
PROMPT
PROMPT TEST 12 : Dean List
EXEC report_pkg.dean_list_report;
--------------------------------------------------
-- TEST 13 : System Summary
--------------------------------------------------
PROMPT
PROMPT TEST 13 : System Summary
EXEC report_pkg.system_summary;
PROMPT
PROMPT ===================================
PROMPT ALL TESTS COMPLETED
PROMPT ===============================
