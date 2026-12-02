
-- =====================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA
-- Object: TRG_SUPPORT_PKG
-- Purpose: Provides shared error handling and
--          maintenance-mode control for triggers.
-- Rules Enforced: None (Support Package)
-- Author: Mugisha Francois
-- Student ID: 20251SEN149
-- =====================================================

CREATE OR REPLACE PACKAGE trg_support_pkg AS

    -- Standard application error codes
    
    c_err_invalid_student      CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active  CONSTANT PLS_INTEGER := -20102;
    c_err_course_full         CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score       CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change        CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use       CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low    CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode    CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low         CONSTANT PLS_INTEGER := -20109;

    -- Public procedure for raising standard errors
    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    );

    -- Public maintenance-mode controls
    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);

    FUNCTION is_maintenance_mode RETURN BOOLEAN;

END trg_support_pkg;
/


-- =====================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA
-- Object: TRG_SUPPORT_PKG BODY
-- Purpose: Implements shared error handling and
--          maintenance-mode control.
-- Rules Enforced: None (Support Package)
-- Author: Mugisha Francois
-- Student ID: 20251SEN149
-- =====================================================

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

    g_maintenance_mode BOOLEAN := FALSE;

    -- Private function: returns a standard error message
    FUNCTION standard_error_message(
        p_code IN PLS_INTEGER
    ) RETURN VARCHAR2 IS
    BEGIN
        CASE p_code
            WHEN c_err_invalid_student THEN
                RETURN 'Invalid student information';
            WHEN c_err_student_not_active THEN
                RETURN 'Student is not active';
            WHEN c_err_course_full THEN
                RETURN 'Course has reached its capacity';
            WHEN c_err_invalid_score THEN
                RETURN 'Invalid score';
            WHEN c_err_grade_change THEN
                RETURN 'Grade cannot be changed independently';
            WHEN c_err_course_in_use THEN
                RETURN 'Course has existing enrollments';
            WHEN c_err_capacity_too_low THEN
                RETURN 'Course capacity is below active enrollments';
            WHEN c_err_maintenance_mode THEN
                RETURN 'Enrollment changes are blocked during maintenance';
            WHEN c_err_gpa_too_low THEN
                RETURN 'Student GPA is too low for this course';
            ELSE
                RETURN 'Unknown application error';
        END CASE;
    END standard_error_message;

    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    ) IS
        v_message VARCHAR2(4000);
    BEGIN
        v_message := standard_error_message(p_code);

        IF p_detail IS NOT NULL THEN
            v_message := v_message || ': ' || p_detail;
        END IF;

        RAISE_APPLICATION_ERROR(p_code, v_message);
    END raise_error;

    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN) IS
    BEGIN
        g_maintenance_mode := p_on;
    END set_maintenance_mode;

    FUNCTION is_maintenance_mode RETURN BOOLEAN IS
    BEGIN
        RETURN g_maintenance_mode;
    END is_maintenance_mode;

END trg_support_pkg;
/

-- Tests OF how our package responds
SET SERVEROUTPUT ON;
DECLARE
BEGIN
    -- Test error -20101
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Testing invalid student'
        );
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(
                'Test 1 SQLCODE: ' || SQLCODE
            );
            DBMS_OUTPUT.PUT_LINE(SQLERRM);

            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('Test 1: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Test 1: FAIL');
            END IF;
    END;

    -- Test error -20108
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'Testing maintenance mode'
        );
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(
                'Test 2 SQLCODE: ' || SQLCODE
            );
            DBMS_OUTPUT.PUT_LINE(SQLERRM);

            IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE('Test 2: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Test 2: FAIL');
            END IF;
    END;
END;
/

--Test of a package from assignment 5
SET SERVEROUTPUT ON;

BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'Grade for 95: ' || reg_util_pkg.letter_grade(95)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Rounded score for 87.3: ' || reg_util_pkg.round_score(87.3)
    );
END;
/

--Test 3: Maintenance Mode Control (ON/OFF Verification)
SET SERVEROUTPUT ON;
BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);

    IF trg_support_pkg.is_maintenance_mode() THEN
        DBMS_OUTPUT.PUT_LINE('Maintenance mode ON: PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Maintenance mode ON: FAIL');
    END IF;

    trg_support_pkg.set_maintenance_mode(FALSE);

    IF NOT trg_support_pkg.is_maintenance_mode() THEN
        DBMS_OUTPUT.PUT_LINE('Maintenance mode OFF: PASS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Maintenance mode OFF: FAIL');
    END IF;
END;
/