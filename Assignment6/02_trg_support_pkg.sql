
-- ============================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA - TRIGGERS
-- Course: INSY 8311 - Database Development with PL/SQL
-- Phase 1: TRG_SUPPORT_PKG - Error Codes and Maintenance Mode
-- Author: Kevin Manzi | ID: 28242
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- 1.1 PACKAGE SPECIFICATION
-- Purpose:
--   Define shared error codes and public procedures/functions
--   used by all Assignment 6 triggers.
-- ============================================================

CREATE OR REPLACE PACKAGE trg_support_pkg AS

    -- --------------------------------------------------------
    -- Error-code constants
    -- --------------------------------------------------------

    -- R1: Invalid student information
    c_err_invalid_student CONSTANT PLS_INTEGER := -20101;

    -- R3: Student is not Active
    c_err_student_not_active CONSTANT PLS_INTEGER := -20102;

    -- R4: Course capacity exceeded
    c_err_course_full CONSTANT PLS_INTEGER := -20103;

    -- R5: Invalid score
    c_err_invalid_score CONSTANT PLS_INTEGER := -20104;

    -- R6: Grade cannot be changed independently
    c_err_grade_change CONSTANT PLS_INTEGER := -20105;

    -- R9: Course cannot be deleted while in use
    c_err_course_in_use CONSTANT PLS_INTEGER := -20106;

    -- R9: Capacity cannot be reduced below active enrollments
    c_err_capacity_too_low CONSTANT PLS_INTEGER := -20107;

    -- R10: Maintenance mode prevents enrollment changes
    c_err_maintenance_mode CONSTANT PLS_INTEGER := -20108;

    -- R11: GPA requirement for 500-level courses
    c_err_gpa_too_low CONSTANT PLS_INTEGER := -20109;


    -- --------------------------------------------------------
    -- Raise standardized application errors
    -- --------------------------------------------------------

    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    );


    -- --------------------------------------------------------
    -- Maintenance mode management
    -- --------------------------------------------------------

    PROCEDURE set_maintenance_mode(
        p_on IN BOOLEAN
    );

    FUNCTION is_maintenance_mode
    RETURN BOOLEAN;

END trg_support_pkg;
/

-- ============================================================
-- 1.2 PACKAGE BODY
-- Purpose:
--   Implement standardized error messages and maintenance
--   mode management.
-- ============================================================

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

    -- --------------------------------------------------------
    -- Private maintenance-mode variable
    -- Initial state: FALSE
    -- --------------------------------------------------------

    g_maintenance_mode BOOLEAN := FALSE;


    -- --------------------------------------------------------
    -- Private function: error_text
    -- Purpose: Return standard error text for each error code.
    -- --------------------------------------------------------

    FUNCTION error_text(
        p_code IN PLS_INTEGER
    )
    RETURN VARCHAR2 IS
    BEGIN

        CASE p_code

            WHEN c_err_invalid_student THEN
                RETURN 'Invalid student information';

            WHEN c_err_student_not_active THEN
                RETURN 'Student is not Active';

            WHEN c_err_course_full THEN
                RETURN 'Course is full';

            WHEN c_err_invalid_score THEN
                RETURN 'Invalid score';

            WHEN c_err_grade_change THEN
                RETURN 'Grade cannot be changed independently of score';

            WHEN c_err_course_in_use THEN
                RETURN 'Course is in use and cannot be deleted';

            WHEN c_err_capacity_too_low THEN
                RETURN 'Course capacity cannot be lower than active enrollments';

            WHEN c_err_maintenance_mode THEN
                RETURN 'Enrollment changes are disabled during maintenance mode';

            WHEN c_err_gpa_too_low THEN
                RETURN 'GPA requirement for 500-level course is not met';

            ELSE
                RETURN 'Unknown Registrar Module error';

        END CASE;

    END error_text;


    -- --------------------------------------------------------
    -- Public procedure: raise_error
    -- Purpose: Raise standardized application errors.
    -- --------------------------------------------------------

    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    )
    IS
        v_message VARCHAR2(2000);
    BEGIN

        v_message := error_text(p_code);

        IF p_detail IS NOT NULL THEN
            v_message := v_message || ': ' || p_detail;
        END IF;

        RAISE_APPLICATION_ERROR(
            p_code,
            v_message
        );

    END raise_error;


    -- --------------------------------------------------------
    -- Public procedure: set_maintenance_mode
    -- Purpose: Enable or disable maintenance mode.
    -- Rule: R10
    -- --------------------------------------------------------

    PROCEDURE set_maintenance_mode(
        p_on IN BOOLEAN
    )
    IS
    BEGIN

        IF p_on IS NULL THEN
            g_maintenance_mode := FALSE;
        ELSE
            g_maintenance_mode := p_on;
        END IF;

    END set_maintenance_mode;


    -- --------------------------------------------------------
    -- Public function: is_maintenance_mode
    -- Purpose: Return the current maintenance-mode state.
    -- Rule: R10
    -- --------------------------------------------------------

    FUNCTION is_maintenance_mode
    RETURN BOOLEAN
    IS
    BEGIN

        RETURN g_maintenance_mode;

    END is_maintenance_mode;


END trg_support_pkg;
/

-- ============================================================
-- 1.3 PACKAGE TESTING
-- Purpose:
--   Verify that two different error codes are raised correctly.
--   Each test has its own exception-handling block.
-- ============================================================

DECLARE

    v_code    PLS_INTEGER;
    v_message VARCHAR2(2000);

BEGIN

    DBMS_OUTPUT.PUT_LINE('====================================');
    DBMS_OUTPUT.PUT_LINE('TRG_SUPPORT_PKG ERROR TESTS');
    DBMS_OUTPUT.PUT_LINE('====================================');


    -- --------------------------------------------------------
    -- TEST 1: Course full error (-20103)
    -- --------------------------------------------------------

    BEGIN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'CS202 has 25 of 25 seats taken'
        );

    EXCEPTION
        WHEN OTHERS THEN

            v_code := SQLCODE;
            v_message := SQLERRM;

            DBMS_OUTPUT.PUT_LINE('TEST 1: COURSE FULL');
            DBMS_OUTPUT.PUT_LINE('SQLCODE: ' || v_code);
            DBMS_OUTPUT.PUT_LINE('SQLERRM: ' || v_message);

            IF v_code = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('RESULT: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('RESULT: FAIL');
            END IF;

    END;


    -- --------------------------------------------------------
    -- TEST 2: Invalid score error (-20104)
    -- --------------------------------------------------------

    BEGIN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_score,
            'Score must be between 0 and 100'
        );

    EXCEPTION
        WHEN OTHERS THEN

            v_code := SQLCODE;
            v_message := SQLERRM;

            DBMS_OUTPUT.PUT_LINE(' ');
            DBMS_OUTPUT.PUT_LINE('TEST 2: INVALID SCORE');
            DBMS_OUTPUT.PUT_LINE('SQLCODE: ' || v_code);
            DBMS_OUTPUT.PUT_LINE('SQLERRM: ' || v_message);

            IF v_code = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('RESULT: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('RESULT: FAIL');
            END IF;

    END;


    DBMS_OUTPUT.PUT_LINE('====================================');
    DBMS_OUTPUT.PUT_LINE('END OF PACKAGE TESTS');
    DBMS_OUTPUT.PUT_LINE('====================================');

END;
/

-- ============================================================
-- END OF PHASE 1
-- ============================================================
