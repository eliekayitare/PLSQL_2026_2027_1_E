-- ===========================================
-- FILE    : 02_trg_support_pkg.sql
-- Purpose : Phase 1 - shared error codes, messages and
--           maintenance mode for all triggers
-- Author  : Kavumbagu Kenny David | ID: 28305
-- ===========================================
SET SERVEROUTPUT ON
SET ECHO ON

-- ===========================================
-- PACKAGE : trg_support_pkg
-- Purpose : one place for trigger error codes, error messages,
--           status values and the maintenance-mode flag (R1-R11)
-- Public  : c_err_invalid_student .. c_err_gpa_too_low (9 codes),
--           c_status_inactive, c_status_suspended,
--           c_status_graduated, c_status_dropped,
--           c_act_insert, c_act_update, c_act_delete,
--           raise_error, set_maintenance_mode, is_maintenance_mode
-- Private : error_text (standard message per code),
--           g_maintenance (the maintenance flag)
-- Author  : Kavumbagu Kenny David | ID: 28305
-- ===========================================
CREATE OR REPLACE PACKAGE trg_support_pkg IS

    -- error codes, one per rule in the rules table
    c_err_invalid_student    CONSTANT PLS_INTEGER := -20101;  -- R1
    c_err_student_not_active CONSTANT PLS_INTEGER := -20102;  -- R3
    c_err_course_full        CONSTANT PLS_INTEGER := -20103;  -- R4
    c_err_invalid_score      CONSTANT PLS_INTEGER := -20104;  -- R5
    c_err_grade_change       CONSTANT PLS_INTEGER := -20105;  -- R6
    c_err_course_in_use      CONSTANT PLS_INTEGER := -20106;  -- R9
    c_err_capacity_too_low   CONSTANT PLS_INTEGER := -20107;  -- R9
    c_err_maintenance_mode   CONSTANT PLS_INTEGER := -20108;  -- R10
    c_err_gpa_too_low        CONSTANT PLS_INTEGER := -20109;  -- R11

    -- status values used by the triggers ('Active' already lives
    -- in reg_constants_pkg.c_status_active from Assignment 5)
    c_status_inactive  CONSTANT VARCHAR2(20) := 'Inactive';
    c_status_suspended CONSTANT VARCHAR2(20) := 'Suspended';
    c_status_graduated CONSTANT VARCHAR2(20) := 'Graduated';
    c_status_dropped   CONSTANT VARCHAR2(20) := 'Dropped';

    -- action codes written to ENROLLMENT_AUDIT (R7)
    c_act_insert CONSTANT CHAR(1) := 'I';
    c_act_update CONSTANT CHAR(1) := 'U';
    c_act_delete CONSTANT CHAR(1) := 'D';

    -- raises p_code with the standard message + optional detail
    PROCEDURE raise_error(p_code   IN PLS_INTEGER,
                          p_detail IN VARCHAR2 DEFAULT NULL);

    -- R10: switch maintenance mode on or off / read it
    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);
    FUNCTION  is_maintenance_mode RETURN BOOLEAN;

END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg IS

    -- private flag: only set_maintenance_mode can change it
    g_maintenance BOOLEAN := FALSE;

    -- -------------------------------------------
    -- FUNCTION: error_text (PRIVATE)
    -- Purpose : standard message for each error code
    -- Params  : p_code IN PLS_INTEGER
    -- Returns : VARCHAR2 message text
    -- -------------------------------------------
    FUNCTION error_text(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE p_code
                 WHEN c_err_invalid_student    THEN 'Invalid student data'
                 WHEN c_err_student_not_active THEN 'Student is not active'
                 WHEN c_err_course_full        THEN 'Course is full'
                 WHEN c_err_invalid_score      THEN 'Invalid score'
                 WHEN c_err_grade_change       THEN
                     'Grade cannot be changed without the score'
                 WHEN c_err_course_in_use      THEN 'Course is in use'
                 WHEN c_err_capacity_too_low   THEN 'Capacity too low'
                 WHEN c_err_maintenance_mode   THEN
                     'Maintenance mode is on, ENROLLMENTS is read-only'
                 WHEN c_err_gpa_too_low        THEN 'GPA too low'
                 ELSE 'Registrar rule violated'
               END;
    END error_text;

    -- -------------------------------------------
    -- PROCEDURE: raise_error
    -- Purpose : raise one error in the standard format
    -- Params  : p_code IN PLS_INTEGER, p_detail IN VARCHAR2 (optional)
    -- Example : 'ORA-20103: Course is full: CS202 has 25 of 25 seats taken'
    -- -------------------------------------------
    PROCEDURE raise_error(p_code   IN PLS_INTEGER,
                          p_detail IN VARCHAR2 DEFAULT NULL) IS
        v_msg VARCHAR2(2000);
    BEGIN
        v_msg := error_text(p_code);
        IF p_detail IS NOT NULL THEN
            v_msg := v_msg || ': ' || p_detail;
        END IF;
        RAISE_APPLICATION_ERROR(p_code, v_msg);
    END raise_error;

    -- -------------------------------------------
    -- PROCEDURE: set_maintenance_mode
    -- Purpose : switch maintenance mode on (TRUE) or off (FALSE)
    -- Params  : p_on IN BOOLEAN (NULL counts as off)
    -- Rules   : R10
    -- -------------------------------------------
    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN) IS
    BEGIN
        g_maintenance := NVL(p_on, FALSE);
    END set_maintenance_mode;

    -- -------------------------------------------
    -- FUNCTION: is_maintenance_mode
    -- Purpose : tells whether maintenance mode is on
    -- Returns : BOOLEAN
    -- Rules   : R10
    -- -------------------------------------------
    FUNCTION is_maintenance_mode RETURN BOOLEAN IS
    BEGIN
        RETURN g_maintenance;
    END is_maintenance_mode;

END trg_support_pkg;
/

COLUMN object_name FORMAT A20
COLUMN object_type FORMAT A15
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'TRG_SUPPORT_PKG';

-- -------------------------------------------
-- Phase 1 test: raise_error with two codes, Assignment 5 helpers,
-- and the maintenance flag
-- -------------------------------------------
BEGIN
    -- test 1: course full
    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                    'CS202 has 25 of 25 seats taken');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
            DBMS_OUTPUT.PUT_LINE('SQLERRM = ' || SQLERRM);
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('Test 1 OK: SQLCODE equals c_err_course_full');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Test 1 WRONG CODE');
            END IF;
    END;

    -- test 2: GPA too low
    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
                                    'CS501 needs 3.0, student has 2.7');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
            DBMS_OUTPUT.PUT_LINE('SQLERRM = ' || SQLERRM);
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('Test 2 OK: SQLCODE equals c_err_gpa_too_low');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Test 2 WRONG CODE');
            END IF;
    END;

    -- Assignment 5 helpers still work
    DBMS_OUTPUT.PUT_LINE('letter_grade(85)  = '
        || reg_util_pkg.letter_grade(85));
    DBMS_OUTPUT.PUT_LINE('letter_grade(59.5)= '
        || reg_util_pkg.letter_grade(59.5));
    DBMS_OUTPUT.PUT_LINE('round_score(87.3) = '
        || reg_util_pkg.round_score(87.3));
    DBMS_OUTPUT.PUT_LINE('round_score(91.2) = '
        || reg_util_pkg.round_score(91.2));

    -- maintenance flag: starts FALSE, can be switched on and off
    IF NOT trg_support_pkg.is_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE('Maintenance mode at start: OFF');
    END IF;
    trg_support_pkg.set_maintenance_mode(TRUE);
    IF trg_support_pkg.is_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE('After set_maintenance_mode(TRUE): ON');
    END IF;
    trg_support_pkg.set_maintenance_mode(FALSE);
    IF NOT trg_support_pkg.is_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE('After set_maintenance_mode(FALSE): OFF');
    END IF;
END;
/
