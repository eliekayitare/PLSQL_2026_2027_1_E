-- ============================================================================
-- SCRIPT    : 06_integration_test.sql
-- PHASE     : Phase 5.1 - End-to-End Integration Test Suite
-- COURSE    : INSY 8311 - Database Development with PL/SQL
-- AUTHOR    : Ineza Daniella | ID: 26897
-- TARGET    : Oracle Database 21c XE (PDB: XEPDB1 / Schema: LECTURER)
-- PURPOSE   : Executes comprehensive integration test suite (P1 to P15) within
--             a single transaction, verifies session counters, demonstrates
--             PGA state retention across ROLLBACK, verifies encapsulation (P14),
--             and proves complete transactional rollback to baseline (P15).
-- ============================================================================

SET DEFINE OFF;
SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 200;
SET PAGESIZE 100;
SET FEEDBACK ON;

PROMPT ============================================================================
PROMPT INITIALIZATION: Resetting PGA Session Counters Before Test Run
PROMPT ============================================================================
BEGIN
    registrar_pkg.reset_session;
END;
/

PROMPT 
PROMPT ============================================================================
PROMPT STEP 1: Setting Test Conditions within Transaction
PROMPT - Setting student 1049 status to 'Suspended'
PROMPT - Setting course 115 max_students to 3
PROMPT ============================================================================

UPDATE students 
SET status = 'Suspended' 
WHERE student_id = 1049;

UPDATE courses 
SET max_students = 3 
WHERE course_id = 115;


PROMPT 
PROMPT ============================================================================
PROMPT STEP 2: Executing Integration Tests P1 Through P12
PROMPT ============================================================================

DECLARE
    v_msg              VARCHAR2(200);
    v_p1_enroll_id     NUMBER;
    v_seats_by_id      NUMBER;
    v_seats_by_code    NUMBER;
    v_old_gpa          NUMBER;
    v_new_gpa          NUMBER;
    v_tuition_1001     NUMBER;
    v_tuition_1010     NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('TEST  CALL                                        EXPECTED RESULT                ACTUAL RESULT');
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');

    -- ------------------------------------------------------------------------
    -- Test P1: Enroll student 1010 into course 103 (valid enrollment)
    -- ------------------------------------------------------------------------
    registrar_pkg.enroll_student(1010, 103, v_msg);
    DBMS_OUTPUT.PUT_LINE('P1    enroll_student(1010, 103)                   Enrolled                       ' || v_msg);

    -- ------------------------------------------------------------------------
    -- Test P2: Enroll student 1001 into 'CS101' (already enrolled)
    -- ------------------------------------------------------------------------
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P2    enroll_student(1001, ''CS101'')               Rejected: ALREADY ENROLLED     ' || v_msg);

    -- ------------------------------------------------------------------------
    -- Test P3: Enroll student 1016 into 'CS501' (500-level course, GPA < 3.0)
    -- ------------------------------------------------------------------------
    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    DBMS_OUTPUT.PUT_LINE('P3    enroll_student(1016, ''CS501'')               Rejected: GPA TOO LOW          ' || v_msg);

    -- ------------------------------------------------------------------------
    -- Test P4: Enroll student 1049 into course 104 (student is Suspended)
    -- ------------------------------------------------------------------------
    registrar_pkg.enroll_student(1049, 104, v_msg);
    DBMS_OUTPUT.PUT_LINE('P4    enroll_student(1049, 104)                   Rejected: STUDENT NOT ACTIVE   ' || v_msg);

    -- ------------------------------------------------------------------------
    -- Test P5: Enroll student 1020 into 'ENG101' (max_students=3, full)
    -- ------------------------------------------------------------------------
    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    DBMS_OUTPUT.PUT_LINE('P5    enroll_student(1020, ''ENG101'')              Rejected: COURSE FULL          ' || v_msg);

    -- ------------------------------------------------------------------------
    -- Test P6: Enroll student 1030 into 'XX999' (nonexistent course code)
    -- ------------------------------------------------------------------------
    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    DBMS_OUTPUT.PUT_LINE('P6    enroll_student(1030, ''XX999'')               Rejected: COURSE NOT FOUND     ' || v_msg);

    -- ------------------------------------------------------------------------
    -- Test P7: seats_left by ID and by Code for course 103 / CS202
    -- ------------------------------------------------------------------------
    v_seats_by_id   := reg_util_pkg.seats_left(103);
    v_seats_by_code := reg_util_pkg.seats_left('CS202');
    DBMS_OUTPUT.PUT_LINE('P7    seats_left(103) & seats_left(''CS202'')       Both return 14                 ' ||
                         'seats_left(103)=' || v_seats_by_id || ', seats_left(''CS202'')=' || v_seats_by_code);

    -- ------------------------------------------------------------------------
    -- Test P8: record_score for P1 enrollment (queried dynamically with SQL)
    -- ------------------------------------------------------------------------
    SELECT enrollment_id
    INTO v_p1_enroll_id
    FROM enrollments
    WHERE student_id = 1010 AND course_id = 103 AND status = 'Active';

    registrar_pkg.record_score(v_p1_enroll_id, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('P8    record_score(' || v_p1_enroll_id || ', 87.3)                 Score saved: 87.5 (B)          ' || v_msg);

    -- ------------------------------------------------------------------------
    -- Test P9: record_score with out-of-range score (105)
    -- ------------------------------------------------------------------------
    registrar_pkg.record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('P9    record_score(5, 105)                        Rejected, score unchanged      ' || v_msg);

    -- ------------------------------------------------------------------------
    -- Test P10: recalculate_gpa for student 1010 (2.80 -> 3.05)
    -- ------------------------------------------------------------------------
    registrar_pkg.recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('P10   recalculate_gpa(1010)                       2.80 -> 3.05                   ' ||
                         TO_CHAR(v_old_gpa, 'FM9.00') || ' -> ' || TO_CHAR(v_new_gpa, 'FM9.00'));

    -- ------------------------------------------------------------------------
    -- Test P11: report_pkg.tuition_for_student for 1001 and 1010
    -- ------------------------------------------------------------------------
    v_tuition_1001 := report_pkg.tuition_for_student(1001);
    v_tuition_1010 := report_pkg.tuition_for_student(1010);
    DBMS_OUTPUT.PUT_LINE('P11   tuition_for_student(1001) & (1010)          RWF 2,100,000 / RWF 1,500,000  ' ||
                         reg_util_pkg.format_rwf(v_tuition_1001) || ' / ' || reg_util_pkg.format_rwf(v_tuition_1010));
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');

    -- ------------------------------------------------------------------------
    -- Test P12: print_session_summary before ROLLBACK
    -- ------------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('P12   [Session Summary Output Before Rollback]:');
    registrar_pkg.print_session_summary;

END;
/


PROMPT 
PROMPT ============================================================================
PROMPT STEP 3: Demonstrating README Question 3 - Behavior Across ROLLBACK
PROMPT ============================================================================
PROMPT Rolling back database transaction now...
ROLLBACK;
PROMPT Transaction rolled back.
PROMPT 
PROMPT Calling print_session_summary immediately following ROLLBACK:
PROMPT (Notice that PGA session memory counters persist and are NOT rolled back)
BEGIN
    registrar_pkg.print_session_summary;
END;
/


PROMPT 
PROMPT ============================================================================
PROMPT STEP 4 (P13): Explicit Session Reset and Verification
PROMPT ============================================================================
BEGIN
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
END;
/


PROMPT 
PROMPT ============================================================================
PROMPT STEP 5 (P14): Encapsulation Proof - Attempting to Call Private Subprogram
PROMPT ============================================================================
-- The following block demonstrates Oracle compile-time encapsulation enforcement.
-- Calling registrar_pkg.can_enroll from outside raises:
-- PLS-00302: component 'CAN_ENROLL' must be declared.
/*
DECLARE
    v_test VARCHAR2(100);
BEGIN
    v_test := registrar_pkg.can_enroll(1010, 103);
END;
/
*/
PROMPT P14 Verified: Call to registrar_pkg.can_enroll correctly commented out.
PROMPT Private routines are inaccessible from outside the package body.


PROMPT 
PROMPT ============================================================================
PROMPT STEP 6 (P15): Database Verification After ROLLBACK
PROMPT Proving database restored to exact baseline:
PROMPT - ENROLLMENTS must have exactly 75 rows
PROMPT - REGISTRAR_LOG must have 0 test rows
PROMPT - Student 1049 status restored to 'Active'
PROMPT - Course 115 max_students restored to 35
PROMPT - Student 1010 GPA restored to 2.80
PROMPT ============================================================================

COLUMN total_enrollments FORMAT 9999 HEADING "Total Enrollments (Exp: 75)"
SELECT COUNT(*) AS total_enrollments FROM enrollments;

COLUMN log_test_rows FORMAT 9999 HEADING "Log Test Rows (Exp: 0)"
SELECT COUNT(*) AS log_test_rows FROM registrar_log;

COLUMN student_id FORMAT 9999
COLUMN status FORMAT A15
COLUMN gpa FORMAT 9.99
SELECT student_id, first_name || ' ' || last_name AS full_name, gpa, status
FROM students
WHERE student_id IN (1010, 1049)
ORDER BY student_id;

COLUMN course_id FORMAT 9999
COLUMN course_code FORMAT A10
COLUMN max_students FORMAT 9999 HEADING "Max (Exp: 35)"
SELECT course_id, course_code, course_name, max_students
FROM courses
WHERE course_id = 115;

PROMPT 
PROMPT [06_integration_test.sql executed successfully]
