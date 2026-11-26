
-- ============================================================
-- ASSIGNMENT 6: GUARDING REGISTRAR DATA - TRIGGERS
-- FILE: 07_trigger_management.sql
-- PHASE 5: TRIGGER MANAGEMENT AND FINAL VERIFICATION
-- AUTHOR: ISARO ROXANE
-- STUDENT ID: 28762
-- SCHEMA: LECTURER
-- DATABASE: XEPDB1
-- ============================================================

SET SERVEROUTPUT ON;
SET FEEDBACK ON;
SET VERIFY OFF;

PROMPT
PROMPT ============================================================
PROMPT PHASE 5 - TRIGGER MANAGEMENT
PROMPT ============================================================

-- ------------------------------------------------------------
-- TEST 1: DISPLAY ALL REGISTRAR TRIGGERS
-- ------------------------------------------------------------

PROMPT
PROMPT TEST 1 - CURRENT TRIGGER STATUS
PROMPT ------------------------------------------------------------

SELECT
    trigger_name,
    table_name,
    triggering_event,
    trigger_type,
    status
FROM user_triggers
WHERE trigger_name IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT',
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE'
)
ORDER BY trigger_name;


-- ------------------------------------------------------------
-- TEST 2: RECORD AUDIT COUNT BEFORE DISABLING THE TRIGGER
-- ------------------------------------------------------------

PROMPT
PROMPT TEST 2 - AUDIT BASELINE
PROMPT ------------------------------------------------------------

SELECT
    COUNT(*) AS AUDIT_ROWS_BEFORE_TEST
FROM enrollment_audit
WHERE enrollment_id = 1;


-- ------------------------------------------------------------
-- TEST 3: DISABLE THE AUDIT TRIGGER
-- DDL commits before and after execution.
-- Ensure there are no pending changes before running this file.
-- ------------------------------------------------------------

PROMPT
PROMPT TEST 3 - DISABLE AUDIT TRIGGER
PROMPT ------------------------------------------------------------

ALTER TRIGGER trg_enrollments_audit DISABLE;

SELECT
    trigger_name,
    status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';


-- ------------------------------------------------------------
-- TEST 4: UPDATE AN ENROLLMENT WHILE AUDIT TRIGGER IS DISABLED
-- The score is assigned its existing value.
-- The audit row count should remain unchanged.
-- The test transaction is rolled back before re-enabling.
-- ------------------------------------------------------------

PROMPT
PROMPT TEST 4 - VERIFY AUDIT TRIGGER DISABLED
PROMPT ------------------------------------------------------------

DECLARE
    v_before NUMBER;
    v_after  NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_before
    FROM enrollment_audit
    WHERE enrollment_id = 1;

    UPDATE enrollments
    SET score = score
    WHERE enrollment_id = 1;

    DBMS_OUTPUT.PUT_LINE(
        'Enrollment rows updated: ' || SQL%ROWCOUNT
    );

    SELECT COUNT(*)
    INTO v_after
    FROM enrollment_audit
    WHERE enrollment_id = 1;

    IF v_after = v_before THEN
        DBMS_OUTPUT.PUT_LINE(
            'PASS - No audit record was generated while the audit trigger was disabled.'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'FAIL - Unexpected audit record count change.'
        );
    END IF;

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE(
        'Test transaction rolled back.'
    );
END;
/


-- ------------------------------------------------------------
-- TEST 5: RE-ENABLE THE AUDIT TRIGGER
-- ------------------------------------------------------------

PROMPT
PROMPT TEST 5 - RE-ENABLE AUDIT TRIGGER
PROMPT ------------------------------------------------------------

ALTER TRIGGER trg_enrollments_audit ENABLE;

SELECT
    trigger_name,
    status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';


-- ------------------------------------------------------------
-- TEST 6: VERIFY ALL EIGHT TRIGGERS ARE ENABLED
-- ------------------------------------------------------------

PROMPT
PROMPT TEST 6 - FINAL TRIGGER STATUS VERIFICATION
PROMPT ------------------------------------------------------------

SELECT
    trigger_name,
    status
FROM user_triggers
WHERE trigger_name IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT',
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE'
)
ORDER BY trigger_name;


DECLARE
    v_total   NUMBER;
    v_enabled NUMBER;
BEGIN
    SELECT COUNT(*),
           SUM(CASE WHEN status = 'ENABLED' THEN 1 ELSE 0 END)
    INTO v_total, v_enabled
    FROM user_triggers
    WHERE trigger_name IN (
        'TRG_STUDENTS_VALIDATE',
        'TRG_ENROLLMENTS_BEFORE_INSERT',
        'TRG_ENROLLMENTS_SCORE',
        'TRG_COURSES_PROTECT',
        'TRG_ENROLLMENTS_AUDIT',
        'TRG_STUDENTS_STATUS_CASCADE',
        'TRG_ENROLLMENTS_CAPACITY',
        'TRG_ENROLLMENTS_MAINTENANCE'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total required triggers: ' || v_total
    );

    DBMS_OUTPUT.PUT_LINE(
        'Enabled triggers: ' || NVL(v_enabled, 0)
    );

    IF v_total = 8 AND v_enabled = 8 THEN
        DBMS_OUTPUT.PUT_LINE(
            'PASS - All eight required triggers are ENABLED.'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'FAIL - Trigger verification requires attention.'
        );
    END IF;
END;
/


-- ------------------------------------------------------------
-- TEST 7: VERIFY PACKAGE VALIDITY
-- ------------------------------------------------------------

PROMPT
PROMPT TEST 7 - PACKAGE VALIDATION
PROMPT ------------------------------------------------------------

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name IN (
    'TRG_SUPPORT_PKG',
    'REG_UTIL_PKG',
    'REG_CONSTANTS_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
AND object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_name, object_type;


-- ------------------------------------------------------------
-- TEST 8: CHECK PACKAGE AND TRIGGER COMPILATION ERRORS
-- ------------------------------------------------------------

PROMPT
PROMPT TEST 8 - COMPILATION ERROR CHECK
PROMPT ------------------------------------------------------------

SELECT
    name,
    type,
    line,
    position,
    text
FROM user_errors
WHERE name IN (
    'TRG_SUPPORT_PKG',
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT',
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE',
    'REG_UTIL_PKG',
    'REG_CONSTANTS_PKG',
    'REGISTRAR_PKG',
    'REPORT_PKG'
)
ORDER BY name, sequence;


-- ------------------------------------------------------------
-- TEST 9: FINAL DATABASE BASELINE
-- ------------------------------------------------------------

PROMPT
PROMPT TEST 9 - FINAL DATABASE BASELINE
PROMPT ------------------------------------------------------------

SELECT COUNT(*) AS TOTAL_STUDENTS
FROM students;

SELECT COUNT(*) AS TOTAL_ENROLLMENTS
FROM enrollments;

SELECT
    course_id,
    course_code,
    max_students
FROM courses
WHERE course_id = 115;

SELECT COUNT(*) AS TOTAL_AUDIT_RECORDS
FROM enrollment_audit;


-- ------------------------------------------------------------
-- FINAL COMPLETION MESSAGE
-- ------------------------------------------------------------

PROMPT
PROMPT ============================================================
PROMPT PHASE 5 - TRIGGER MANAGEMENT COMPLETED
PROMPT ============================================================
