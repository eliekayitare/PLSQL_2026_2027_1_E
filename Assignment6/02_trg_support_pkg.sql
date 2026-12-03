-- ===========================================
-- ASSIGNMENT : 6
-- FILE : 02_trg_support_pkg.sql
-- PHASE : 1 - TRIGGER SUPPORT PACKAGE
-- Author : Timee Niwe | ID: 20251SEN047
-- ===========================================


-- ===========================================
-- PACKAGE : trg_support_pkg
-- Purpose : Centralize trigger error handling
--           and control maintenance mode.
-- Rules : R1, R3, R4, R5, R6, R9, R10, R11
-- ===========================================


-- ===========================================
-- PACKAGE SPECIFICATION
-- ===========================================

CREATE OR REPLACE PACKAGE trg_support_pkg AS

    -- ---------------------------------------
    -- ERROR CODE CONSTANTS
    -- ---------------------------------------

    c_err_invalid_student CONSTANT PLS_INTEGER := -20101;

    c_err_student_not_active CONSTANT PLS_INTEGER := -20102;

    c_err_course_full CONSTANT PLS_INTEGER := -20103;

    c_err_invalid_score CONSTANT PLS_INTEGER := -20104;

    c_err_grade_change CONSTANT PLS_INTEGER := -20105;

    c_err_course_in_use CONSTANT PLS_INTEGER := -20106;

    c_err_capacity_too_low CONSTANT PLS_INTEGER := -20107;

    c_err_maintenance_mode CONSTANT PLS_INTEGER := -20108;

    c_err_gpa_too_low CONSTANT PLS_INTEGER := -20109;


    -- ---------------------------------------
    -- PUBLIC PROCEDURES AND FUNCTIONS
    -- ---------------------------------------

    PROCEDURE raise_error(
        p_code IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    );


    PROCEDURE set_maintenance_mode(
        p_on IN BOOLEAN
    );


    FUNCTION is_maintenance_mode
    RETURN BOOLEAN;


END trg_support_pkg;
/

SHOW ERRORS PACKAGE trg_support_pkg;


-- ===========================================
-- PACKAGE BODY
-- ===========================================

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS


    -- ---------------------------------------
    -- PRIVATE VARIABLE
    -- Stores the current maintenance mode.
    -- Initially disabled.
    -- ---------------------------------------

    g_maintenance_mode BOOLEAN := FALSE;


    -- ---------------------------------------
    -- PRIVATE FUNCTION : error_message
    -- Purpose : Return a standard message
    --           for each error code.
    -- ---------------------------------------

    FUNCTION error_message(
        p_code IN PLS_INTEGER
    ) RETURN VARCHAR2
    IS
    BEGIN

        CASE p_code

            WHEN c_err_invalid_student THEN
                RETURN 'Invalid student';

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
                RETURN 'Maintenance mode is enabled';

            WHEN c_err_gpa_too_low THEN
                RETURN 'GPA is too low for a 500-level course';

            ELSE
                RETURN 'Unknown database rule violation';

        END CASE;

    END error_message;


    -- ---------------------------------------
    -- PROCEDURE : raise_error
    -- Purpose : Raise standardized application
    --           errors using RAISE_APPLICATION_ERROR.
    -- ---------------------------------------

    PROCEDURE raise_error(
        p_code IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    )
    IS
        v_message VARCHAR2(2000);
    BEGIN

        v_message := error_message(p_code);

        IF p_detail IS NOT NULL THEN

            v_message := v_message || ': ' || p_detail;

        END IF;

        RAISE_APPLICATION_ERROR(
            p_code,
            v_message
        );

    END raise_error;


    -- ---------------------------------------
    -- PROCEDURE : set_maintenance_mode
    -- Purpose : Enable or disable maintenance mode.
    -- ---------------------------------------

    PROCEDURE set_maintenance_mode(
        p_on IN BOOLEAN
    )
    IS
    BEGIN

        g_maintenance_mode := p_on;

    END set_maintenance_mode;


    -- ---------------------------------------
    -- FUNCTION : is_maintenance_mode
    -- Purpose : Return the current maintenance
    --           mode status.
    -- ---------------------------------------

    FUNCTION is_maintenance_mode
    RETURN BOOLEAN
    IS
    BEGIN

        RETURN g_maintenance_mode;

    END is_maintenance_mode;


END trg_support_pkg;
/

SHOW ERRORS PACKAGE BODY trg_support_pkg;


-- ===========================================
-- END OF TRG_SUPPORT_PKG
-- ===========================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'TRG_SUPPORT_PKG'
ORDER BY OBJECT_TYPE;

SET SERVEROUTPUT ON;

DECLARE
BEGIN

    -- TEST 1: Invalid student error.

    BEGIN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Test student'
        );

    EXCEPTION
        WHEN OTHERS THEN

            DBMS_OUTPUT.PUT_LINE('TEST 1');
            DBMS_OUTPUT.PUT_LINE('SQLCODE: ' || SQLCODE);
            DBMS_OUTPUT.PUT_LINE('SQLERRM: ' || SQLERRM);

            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL');
            END IF;

    END;


    -- TEST 2: Course full error.

    BEGIN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'CS202 has 25 of 25 seats taken'
        );

    EXCEPTION
        WHEN OTHERS THEN

            DBMS_OUTPUT.PUT_LINE('TEST 2');
            DBMS_OUTPUT.PUT_LINE('SQLCODE: ' || SQLCODE);
            DBMS_OUTPUT.PUT_LINE('SQLERRM: ' || SQLERRM);

            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL');
            END IF;

    END;


    -- TEST 3: Verify maintenance mode.

    DBMS_OUTPUT.PUT_LINE('TEST 3');

    IF NOT trg_support_pkg.is_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE('Maintenance mode initially OFF: PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Maintenance mode initially OFF: FAIL');
    END IF;


    trg_support_pkg.set_maintenance_mode(TRUE);

    IF trg_support_pkg.is_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE('Maintenance mode ON: PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Maintenance mode ON: FAIL');
    END IF;


    trg_support_pkg.set_maintenance_mode(FALSE);

    IF NOT trg_support_pkg.is_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE('Maintenance mode OFF: PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Maintenance mode OFF: FAIL');
    END IF;


    -- TEST 4: Verify Assignment 5 utility functions.

    DBMS_OUTPUT.PUT_LINE('TEST 4');

    DBMS_OUTPUT.PUT_LINE(
        'Grade for 95: ' || reg_util_pkg.letter_grade(95)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Rounded score for 87.3: ' || reg_util_pkg.round_score(87.3)
    );

END;
/