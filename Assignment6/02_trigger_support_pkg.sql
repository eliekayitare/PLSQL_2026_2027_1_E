
-- ============================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA - TRIGGERS
-- PHASE 1: TRG_SUPPORT_PKG
-- File: 02_trigger_support_pkg.sql
-- Author: Umwali Keza Kenia | ID: 29079
-- Purpose: Centralized error handling and maintenance mode.
-- ============================================================


-- ============================================================
-- STEP 1: PACKAGE SPECIFICATION
-- ============================================================

CREATE OR REPLACE PACKAGE trg_support_pkg AS

    -- Error-code constants
    c_err_invalid_student     CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active  CONSTANT PLS_INTEGER := -20102;
    c_err_course_full         CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score       CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change        CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use       CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low    CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode    CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low         CONSTANT PLS_INTEGER := -20109;

    -- Centralized error handling
    PROCEDURE raise_error(
        p_code IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    );

    -- Maintenance-mode controls
    PROCEDURE set_maintenance_mode(
        p_on IN BOOLEAN
    );

    FUNCTION is_maintenance_mode
        RETURN BOOLEAN;

END trg_support_pkg;
/


-- ============================================================
-- STEP 2: PACKAGE BODY
-- ============================================================

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

    -- Private maintenance-mode variable
    g_maintenance_mode BOOLEAN := FALSE;


    -- Private function for standard error messages
    FUNCTION get_error_text(
        p_code IN PLS_INTEGER
    ) RETURN VARCHAR2 IS
    BEGIN
        CASE p_code
            WHEN c_err_invalid_student THEN
                RETURN 'Invalid student data';

            WHEN c_err_student_not_active THEN
                RETURN 'Student is not active';

            WHEN c_err_course_full THEN
                RETURN 'Course is full';

            WHEN c_err_invalid_score THEN
                RETURN 'Invalid score';

            WHEN c_err_grade_change THEN
                RETURN 'Grade cannot be changed independently';

            WHEN c_err_course_in_use THEN
                RETURN 'Course is in use';

            WHEN c_err_capacity_too_low THEN
                RETURN 'Course capacity is too low';

            WHEN c_err_maintenance_mode THEN
                RETURN 'System is in maintenance mode';

            WHEN c_err_gpa_too_low THEN
                RETURN 'Student GPA is too low';

            ELSE
                RETURN 'Unknown registrar error';
        END CASE;
    END get_error_text;


    -- Raise standardized application errors
    PROCEDURE raise_error(
        p_code IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    ) IS
        v_message VARCHAR2(2000);
    BEGIN
        v_message := get_error_text(p_code);

        IF p_detail IS NOT NULL THEN
            v_message := v_message || ': ' || p_detail;
        END IF;

        RAISE_APPLICATION_ERROR(p_code, v_message);
    END raise_error;


    -- Enable or disable maintenance mode
    PROCEDURE set_maintenance_mode(
        p_on IN BOOLEAN
    ) IS
    BEGIN
        g_maintenance_mode := p_on;
    END set_maintenance_mode;


    -- Return current maintenance-mode state
    FUNCTION is_maintenance_mode
        RETURN BOOLEAN IS
    BEGIN
        RETURN g_maintenance_mode;
    END is_maintenance_mode;


END trg_support_pkg;
/


-- ============================================================
-- STEP 3: VERIFY PACKAGE COMPILATION
-- ============================================================

COLUMN OBJECT_NAME FORMAT A25
COLUMN OBJECT_TYPE FORMAT A22
COLUMN STATUS FORMAT A10

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'TRG_SUPPORT_PKG'
  AND OBJECT_TYPE IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY OBJECT_TYPE;


-- ============================================================
-- STEP 4: TEST CENTRALIZED ERROR HANDLING
-- Each error is tested in its own inner block.
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE
    v_code PLS_INTEGER;
BEGIN

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('CENTRALIZED ERROR HANDLING TESTS');
    DBMS_OUTPUT.PUT_LINE('========================================');

    -- TEST 1: Invalid student
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Student information is invalid'
        );

        DBMS_OUTPUT.PUT_LINE('TEST 1: FAIL - Error was not raised');

    EXCEPTION
        WHEN OTHERS THEN
            v_code := SQLCODE;

            DBMS_OUTPUT.PUT_LINE('TEST 1 SQLCODE: ' || v_code);
            DBMS_OUTPUT.PUT_LINE('TEST 1 SQLERRM: ' || SQLERRM);

            IF v_code = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('TEST 1: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('TEST 1: FAIL');
            END IF;
    END;


    -- TEST 2: Course full
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'CS202 has 25 of 25 seats taken'
        );

        DBMS_OUTPUT.PUT_LINE('TEST 2: FAIL - Error was not raised');

    EXCEPTION
        WHEN OTHERS THEN
            v_code := SQLCODE;

            DBMS_OUTPUT.PUT_LINE('TEST 2 SQLCODE: ' || v_code);
            DBMS_OUTPUT.PUT_LINE('TEST 2 SQLERRM: ' || SQLERRM);

            IF v_code = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('TEST 2: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('TEST 2: FAIL');
            END IF;
    END;

    DBMS_OUTPUT.PUT_LINE('========================================');

END;
/


-- ============================================================
-- STEP 5: VERIFY ASSIGNMENT 5 UTILITY FUNCTIONS
-- ============================================================

SELECT
    92.5 AS ORIGINAL_SCORE,
    reg_util_pkg.letter_grade(92.5) AS LETTER_GRADE,
    reg_util_pkg.round_score(92.5) AS ROUNDED_SCORE
FROM DUAL;

SELECT
    87.3 AS ORIGINAL_SCORE,
    reg_util_pkg.letter_grade(87.3) AS LETTER_GRADE,
    reg_util_pkg.round_score(87.3) AS ROUNDED_SCORE
FROM DUAL;


-- ============================================================
-- STEP 6: VERIFY MAINTENANCE MODE
-- ============================================================

BEGIN

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('MAINTENANCE MODE VERIFICATION');
    DBMS_OUTPUT.PUT_LINE('========================================');

    -- TEST 3: Maintenance mode initially OFF
    IF trg_support_pkg.is_maintenance_mode() = FALSE THEN
        DBMS_OUTPUT.PUT_LINE(
            'TEST 3: PASS - Maintenance mode initially OFF'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'TEST 3: FAIL - Maintenance mode initially ON'
        );
    END IF;

    -- TEST 4: Enable maintenance mode
    trg_support_pkg.set_maintenance_mode(TRUE);

    IF trg_support_pkg.is_maintenance_mode() = TRUE THEN
        DBMS_OUTPUT.PUT_LINE(
            'TEST 4: PASS - Maintenance mode enabled'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'TEST 4: FAIL - Maintenance mode not enabled'
        );
    END IF;

    -- TEST 5: Disable maintenance mode
    trg_support_pkg.set_maintenance_mode(FALSE);

    IF trg_support_pkg.is_maintenance_mode() = FALSE THEN
        DBMS_OUTPUT.PUT_LINE(
            'TEST 5: PASS - Maintenance mode disabled'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'TEST 5: FAIL - Maintenance mode not disabled'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('MAINTENANCE MODE TESTS COMPLETED');
    DBMS_OUTPUT.PUT_LINE('========================================');

END;
/
