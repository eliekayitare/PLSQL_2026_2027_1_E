
-- ============================================================
-- AUCA REGISTRAR MODULE 2.0
-- ASSIGNMENT 5 - PHASE 5.1
-- FILE: 06_integration_test.sql
-- INTEGRATION TEST
-- ============================================================

SET SERVEROUTPUT ON;
SET FEEDBACK ON;
SET VERIFY OFF;

PROMPT ============================================================
PROMPT PHASE 5.1 - INTEGRATION TEST
PROMPT ============================================================

-- ------------------------------------------------------------
-- RECORD BASELINE COUNTS BEFORE THE TEST
-- ------------------------------------------------------------

VARIABLE baseline_enrollments NUMBER;
VARIABLE baseline_logs NUMBER;

BEGIN
    SELECT COUNT(*)
    INTO :baseline_enrollments
    FROM enrollments;

    SELECT COUNT(*)
    INTO :baseline_logs
    FROM registrar_log;

    DBMS_OUTPUT.PUT_LINE(
        'Initial enrollment count: ' || :baseline_enrollments
    );

    DBMS_OUTPUT.PUT_LINE(
        'Initial log count: ' || :baseline_logs
    );
END;
/

-- The assignment expects 75 enrollment rows before testing.
-- The test changes below will be rolled back.

-- ------------------------------------------------------------
-- PREPARE TEST CONDITIONS
-- ------------------------------------------------------------

PROMPT
PROMPT PREPARING TEST CONDITIONS
PROMPT ------------------------------------------------------------

UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

-- ------------------------------------------------------------
-- P1 - SUCCESSFUL ENROLLMENT
-- ------------------------------------------------------------

PROMPT
PROMPT P1 - SUCCESSFUL ENROLLMENT
PROMPT ------------------------------------------------------------

DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(
        1010,
        103,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P1: ' || v_message);
END;
/

-- ------------------------------------------------------------
-- P2 - ALREADY ENROLLED
-- ------------------------------------------------------------

PROMPT
PROMPT P2 - ALREADY ENROLLED
PROMPT ------------------------------------------------------------

DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(
        1001,
        'CS101',
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P2: ' || v_message);
END;
/

-- ------------------------------------------------------------
-- P3 - GPA TOO LOW
-- ------------------------------------------------------------

PROMPT
PROMPT P3 - GPA TOO LOW
PROMPT ------------------------------------------------------------

DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(
        1016,
        'CS501',
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P3: ' || v_message);
END;
/

-- ------------------------------------------------------------
-- P4 - STUDENT NOT ACTIVE
-- ------------------------------------------------------------

PROMPT
PROMPT P4 - STUDENT NOT ACTIVE
PROMPT ------------------------------------------------------------

DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(
        1049,
        104,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P4: ' || v_message);
END;
/

-- ------------------------------------------------------------
-- P5 - COURSE FULL
-- ------------------------------------------------------------

PROMPT
PROMPT P5 - COURSE FULL
PROMPT ------------------------------------------------------------

DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(
        1020,
        'ENG101',
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P5: ' || v_message);
END;
/

-- ------------------------------------------------------------
-- P6 - COURSE NOT FOUND
-- ------------------------------------------------------------

PROMPT
PROMPT P6 - COURSE NOT FOUND
PROMPT ------------------------------------------------------------

DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(
        1030,
        'XX999',
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P6: ' || v_message);
END;
/

-- ------------------------------------------------------------
-- P7 - SEATS LEFT
-- ------------------------------------------------------------

PROMPT
PROMPT P7 - SEATS LEFT
PROMPT ------------------------------------------------------------

BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'Seats left for course 103: ' ||
        reg_util_pkg.seats_left(103)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Seats left for CS202: ' ||
        reg_util_pkg.seats_left('CS202')
    );
END;
/

-- ------------------------------------------------------------
-- P8 - RECORD VALID SCORE
-- ------------------------------------------------------------

PROMPT
PROMPT P8 - RECORD VALID SCORE
PROMPT ------------------------------------------------------------

DECLARE
    v_enrollment_id NUMBER;
    v_message VARCHAR2(200);
BEGIN
    SELECT enrollment_id
    INTO v_enrollment_id
    FROM (
        SELECT enrollment_id
        FROM enrollments
        WHERE student_id = 1010
          AND course_id = 103
        ORDER BY enrollment_id DESC
    )
    WHERE ROWNUM = 1;

    DBMS_OUTPUT.PUT_LINE(
        'P1 enrollment ID: ' || v_enrollment_id
    );

    registrar_pkg.record_score(
        v_enrollment_id,
        87.3,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE('P8: ' || v_message);
END;
/

-- ------------------------------------------------------------
-- P9 - INVALID SCORE
-- ------------------------------------------------------------

PROMPT
PROMPT P9 - INVALID SCORE
PROMPT ------------------------------------------------------------

DECLARE
    v_message VARCHAR2(200);
    v_score_before NUMBER;
    v_score_after NUMBER;
BEGIN
    SELECT score
    INTO v_score_before
    FROM enrollments
    WHERE enrollment_id = 5;

    registrar_pkg.record_score(
        5,
        105,
        v_message
    );

    SELECT score
    INTO v_score_after
    FROM enrollments
    WHERE enrollment_id = 5;

    DBMS_OUTPUT.PUT_LINE('P9: ' || v_message);

    DBMS_OUTPUT.PUT_LINE(
        'Score before: ' || NVL(TO_CHAR(v_score_before), 'NULL')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Score after: ' || NVL(TO_CHAR(v_score_after), 'NULL')
    );

    IF NVL(v_score_before, -1) = NVL(v_score_after, -1) THEN
        DBMS_OUTPUT.PUT_LINE('Score unchanged: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Score unchanged: NO');
    END IF;
END;
/

-- ------------------------------------------------------------
-- P10 - RECALCULATE GPA
-- ------------------------------------------------------------

PROMPT
PROMPT P10 - RECALCULATE GPA
PROMPT ------------------------------------------------------------

DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    registrar_pkg.recalculate_gpa(
        1010,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE(
        'Old GPA: ' || TO_CHAR(v_old_gpa, 'FM990.00')
    );

    DBMS_OUTPUT.PUT_LINE(
        'New GPA: ' || TO_CHAR(v_new_gpa, 'FM990.00')
    );
END;
/

-- ------------------------------------------------------------
-- P11 - TUITION CALCULATION
-- ------------------------------------------------------------

PROMPT
PROMPT P11 - TUITION CALCULATION
PROMPT ------------------------------------------------------------

BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'Student 1001 Tuition: ' ||
        report_pkg.tuition_for_student(1001)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Student 1010 Tuition: ' ||
        report_pkg.tuition_for_student(1010)
    );
END;
/

-- ------------------------------------------------------------
-- P12 - PRINT SESSION SUMMARY
-- ------------------------------------------------------------

PROMPT
PROMPT P12 - SESSION SUMMARY
PROMPT ------------------------------------------------------------

BEGIN
    registrar_pkg.print_session_summary;
END;
/

-- ------------------------------------------------------------
-- P13 - RESET SESSION AND PRINT SUMMARY
-- ------------------------------------------------------------

PROMPT
PROMPT P13 - RESET SESSION
PROMPT ------------------------------------------------------------

BEGIN
    registrar_pkg.reset_session;

    registrar_pkg.print_session_summary;
END;
/

-- ------------------------------------------------------------
-- ROLLBACK THE TEST TRANSACTION
-- ------------------------------------------------------------

PROMPT
PROMPT ROLLING BACK TEST TRANSACTION
PROMPT ------------------------------------------------------------

ROLLBACK;

-- ------------------------------------------------------------
-- SESSION SUMMARY AFTER ROLLBACK
-- README QUESTION 3
-- ------------------------------------------------------------

PROMPT
PROMPT SESSION SUMMARY AFTER ROLLBACK
PROMPT ------------------------------------------------------------

BEGIN
    registrar_pkg.print_session_summary;
END;
/

-- ------------------------------------------------------------
-- P15 - VERIFY ROLLBACK
-- ------------------------------------------------------------

PROMPT
PROMPT P15 - VERIFY ROLLBACK
PROMPT ------------------------------------------------------------

DECLARE
    v_enrollment_count NUMBER;
    v_log_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_enrollment_count
    FROM enrollments;

    SELECT COUNT(*)
    INTO v_log_count
    FROM registrar_log;

    DBMS_OUTPUT.PUT_LINE(
        'Enrollment count after rollback: ' ||
        v_enrollment_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Log count after rollback: ' ||
        v_log_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Initial enrollment count: ' ||
        :baseline_enrollments
    );

    DBMS_OUTPUT.PUT_LINE(
        'Initial log count: ' ||
        :baseline_logs
    );

    IF v_enrollment_count = 75
       AND v_enrollment_count = :baseline_enrollments
       AND v_log_count = :baseline_logs
    THEN
        DBMS_OUTPUT.PUT_LINE(
            'P15: ROLLBACK VERIFIED SUCCESSFULLY'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'P15: CHECK DATABASE COUNTS'
        );
    END IF;
END;
/

PROMPT
PROMPT ============================================================
PROMPT PHASE 5.1 INTEGRATION TEST COMPLETED
PROMPT ============================================================
