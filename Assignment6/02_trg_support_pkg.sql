-- ============================================================================
-- SCRIPT  : 02_trg_support_pkg.sql
-- PURPOSE : Phase 1 - Create trg_support_pkg (error-code constants,
--           raise_error procedure, and maintenance mode controls) + test block.
-- AUTHOR  : Senga Samuel Beni | ID: 24002
-- ============================================================================

SET SERVEROUTPUT ON;

-- ----------------------------------------------------------------------------
-- 1. Package Specification
-- ----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE trg_support_pkg AS

    -- Error-code constants (-20101 through -20109)
    c_err_invalid_student    CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active CONSTANT PLS_INTEGER := -20102;
    c_err_course_full        CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score      CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change       CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use      CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low   CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode   CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low        CONSTANT PLS_INTEGER := -20109;

    -- Raise a standardized application error with optional detail
    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    );

    -- Rule R10 Maintenance Mode controls
    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);
    FUNCTION  is_maintenance_mode RETURN BOOLEAN;

END trg_support_pkg;
/

-- ----------------------------------------------------------------------------
-- 2. Package Body
-- ----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

    -- Private state variable (only modifiable via set_maintenance_mode)
    g_maintenance_mode BOOLEAN := FALSE;

    -- Private helper returning the standard message text for each error code
    FUNCTION get_error_text(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        CASE p_code
            WHEN c_err_invalid_student    THEN RETURN 'Student does not exist';
            WHEN c_err_student_not_active THEN RETURN 'Student is not Active';
            WHEN c_err_course_full        THEN RETURN 'Course is full';
            WHEN c_err_invalid_score      THEN RETURN 'Score must be between 0 and 100';
            WHEN c_err_grade_change       THEN RETURN 'Grade cannot be changed directly; update score instead';
            WHEN c_err_course_in_use      THEN RETURN 'Course has enrollments and cannot be deleted';
            WHEN c_err_capacity_too_low   THEN RETURN 'New capacity is lower than active enrollment count';
            WHEN c_err_maintenance_mode   THEN RETURN 'System is in maintenance mode; enrollment changes are blocked';
            WHEN c_err_gpa_too_low        THEN RETURN 'Student GPA is too low to enroll in additional courses';
            ELSE RETURN 'Unknown application error';
        END CASE;
    END get_error_text;

    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    ) IS
        v_msg VARCHAR2(500);
    BEGIN
        v_msg := get_error_text(p_code);

        IF p_detail IS NOT NULL THEN
            v_msg := v_msg || ': ' || p_detail;
        END IF;

        RAISE_APPLICATION_ERROR(p_code, v_msg);
    END raise_error;

    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN) IS
    BEGIN
        g_maintenance_mode := NVL(p_on, FALSE);
    END set_maintenance_mode;

    FUNCTION is_maintenance_mode RETURN BOOLEAN IS
    BEGIN
        RETURN g_maintenance_mode;
    END is_maintenance_mode;

END trg_support_pkg;
/

SHOW ERRORS PACKAGE trg_support_pkg;
SHOW ERRORS PACKAGE BODY trg_support_pkg;

-- ----------------------------------------------------------------------------
-- 3. Phase 1 Verification Block (Before Triggers Exist)
-- ----------------------------------------------------------------------------
DECLARE
    v_grade VARCHAR2(2);
    v_score NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== Phase 1 Verification: trg_support_pkg ===');

    -- Test 1: c_err_course_full (-20103)
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'CS202 has 25 of 25 seats taken'
        );
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Test 1 SQLCODE : ' || SQLCODE ||
                                 ' (Expected: ' || trg_support_pkg.c_err_course_full || ')');
            DBMS_OUTPUT.PUT_LINE('Test 1 SQLERRM : ' || SQLERRM);
    END;

    -- Test 2: c_err_invalid_score (-20104)
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_score,
            'Score 105 is out of range'
        );
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Test 2 SQLCODE : ' || SQLCODE ||
                                 ' (Expected: ' || trg_support_pkg.c_err_invalid_score || ')');
            DBMS_OUTPUT.PUT_LINE('Test 2 SQLERRM : ' || SQLERRM);
    END;

    -- Test 3: Verify maintenance mode toggle
    DBMS_OUTPUT.PUT_LINE('Default maintenance mode : ' ||
        CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'TRUE' ELSE 'FALSE' END);
    trg_support_pkg.set_maintenance_mode(TRUE);
    DBMS_OUTPUT.PUT_LINE('After TRUE toggle        : ' ||
        CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'TRUE' ELSE 'FALSE' END);
    trg_support_pkg.set_maintenance_mode(FALSE);
    DBMS_OUTPUT.PUT_LINE('After FALSE reset        : ' ||
        CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'TRUE' ELSE 'FALSE' END);

    -- Test 4: Verify Assignment 5 reg_util_pkg functions still work properly
    v_grade := reg_util_pkg.letter_grade(86);
    v_score := reg_util_pkg.round_score(87.456);
    DBMS_OUTPUT.PUT_LINE('reg_util_pkg.letter_grade(86)     = ' || v_grade);
    DBMS_OUTPUT.PUT_LINE('reg_util_pkg.round_score(87.456)  = ' || v_score);
END;
/