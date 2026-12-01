-- ===========================================
-- PACKAGE : trg_support_pkg
-- Purpose : shared trigger logic - error codes, standard error
--           messages, maintenance mode (R10) and status values
-- Public  : c_err_invalid_student .. c_err_gpa_too_low (9 codes),
--           status and audit-action constants,
--           raise_error, set_maintenance_mode, is_maintenance_mode
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================

SET SERVEROUTPUT ON SIZE UNLIMITED

CREATE OR REPLACE PACKAGE trg_support_pkg IS

    c_err_invalid_student     CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active  CONSTANT PLS_INTEGER := -20102;
    c_err_course_full         CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score       CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change        CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use       CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low    CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode    CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low         CONSTANT PLS_INTEGER := -20109;

    c_status_active           CONSTANT VARCHAR2(20) := reg_constants_pkg.c_student_active;
    c_status_inactive         CONSTANT VARCHAR2(20) := 'Inactive';
    c_status_suspended        CONSTANT VARCHAR2(20) := 'Suspended';
    c_status_graduated        CONSTANT VARCHAR2(20) := 'Graduated';
    c_status_dropped          CONSTANT VARCHAR2(20) := 'Dropped';

    c_action_insert           CONSTANT CHAR(1) := 'I';
    c_action_update           CONSTANT CHAR(1) := 'U';
    c_action_delete           CONSTANT CHAR(1) := 'D';

    PROCEDURE raise_error(p_code   IN PLS_INTEGER,
                          p_detail IN VARCHAR2 DEFAULT NULL);

    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);

    FUNCTION is_maintenance_mode RETURN BOOLEAN;

END trg_support_pkg;
/
SHOW ERRORS PACKAGE trg_support_pkg

CREATE OR REPLACE PACKAGE BODY trg_support_pkg IS

    g_maintenance_mode BOOLEAN := FALSE;

    -- -------------------------------------------
    -- error_text (PRIVATE)
    -- Purpose : standard text for each error code
    -- Params  : p_code IN
    -- Rules   : R1, R3, R4, R5, R6, R9, R10, R11
    -- -------------------------------------------
    FUNCTION error_text(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE p_code
                   WHEN c_err_invalid_student    THEN 'Invalid student'
                   WHEN c_err_student_not_active THEN 'Student is not active'
                   WHEN c_err_course_full        THEN 'Course is full'
                   WHEN c_err_invalid_score      THEN 'Invalid score'
                   WHEN c_err_grade_change       THEN 'Grade can only change through the score'
                   WHEN c_err_course_in_use      THEN 'Course is in use'
                   WHEN c_err_capacity_too_low   THEN 'Capacity too low'
                   WHEN c_err_maintenance_mode   THEN 'Maintenance mode is on'
                   WHEN c_err_gpa_too_low        THEN 'GPA too low'
                   ELSE 'Registrar rule violated'
               END;
    END error_text;

    -- -------------------------------------------
    -- raise_error
    -- Purpose : raise an application error with the standard message
    -- Params  : p_code IN (a c_err_ constant), p_detail IN (optional)
    -- Rules   : used by every trigger for every error
    -- -------------------------------------------
    PROCEDURE raise_error(p_code   IN PLS_INTEGER,
                          p_detail IN VARCHAR2 DEFAULT NULL) IS
        v_message VARCHAR2(2000);
    BEGIN
        v_message := error_text(p_code);

        IF p_detail IS NOT NULL THEN
            v_message := v_message || ': ' || p_detail;
        END IF;

        RAISE_APPLICATION_ERROR(p_code, v_message);
    END raise_error;

    -- -------------------------------------------
    -- set_maintenance_mode
    -- Purpose : switch maintenance mode on or off
    -- Params  : p_on IN (NULL counts as FALSE)
    -- Rules   : R10
    -- -------------------------------------------
    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN) IS
    BEGIN
        g_maintenance_mode := NVL(p_on, FALSE);
    END set_maintenance_mode;

    -- -------------------------------------------
    -- is_maintenance_mode
    -- Purpose : tell if maintenance mode is on
    -- Params  : none
    -- Rules   : R10
    -- -------------------------------------------
    FUNCTION is_maintenance_mode RETURN BOOLEAN IS
    BEGIN
        RETURN g_maintenance_mode;
    END is_maintenance_mode;

END trg_support_pkg;
/
SHOW ERRORS PACKAGE BODY trg_support_pkg

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'TRG_SUPPORT_PKG'
ORDER BY object_type;

PROMPT ===== Test: raise_error with two codes, maintenance mode, Assignment 5 functions =====

BEGIN
    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'CS202 has 25 of 25 seats taken');
        DBMS_OUTPUT.PUT_LINE('FAIL: no error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
            DBMS_OUTPUT.PUT_LINE('SQLERRM = ' || SQLERRM);
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('PASS: SQLCODE equals c_err_course_full');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: SQLCODE is not c_err_course_full');
            END IF;
    END;

    DBMS_OUTPUT.PUT_LINE('---');

    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low, 'CS501 needs 3.0, student has 2.7');
        DBMS_OUTPUT.PUT_LINE('FAIL: no error was raised');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE);
            DBMS_OUTPUT.PUT_LINE('SQLERRM = ' || SQLERRM);
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('PASS: SQLCODE equals c_err_gpa_too_low');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: SQLCODE is not c_err_gpa_too_low');
            END IF;
    END;

    DBMS_OUTPUT.PUT_LINE('---');
    DBMS_OUTPUT.PUT_LINE('Maintenance mode at start : '
                         || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
    trg_support_pkg.set_maintenance_mode(TRUE);
    DBMS_OUTPUT.PUT_LINE('After set_maintenance_mode(TRUE)  : '
                         || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);
    trg_support_pkg.set_maintenance_mode(FALSE);
    DBMS_OUTPUT.PUT_LINE('After set_maintenance_mode(FALSE) : '
                         || CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON' ELSE 'OFF' END);

    DBMS_OUTPUT.PUT_LINE('---');
    DBMS_OUTPUT.PUT_LINE('letter_grade(92.5) = ' || reg_util_pkg.letter_grade(92.5) || '   (expected A)');
    DBMS_OUTPUT.PUT_LINE('letter_grade(59.9) = ' || reg_util_pkg.letter_grade(59.9) || '   (expected F)');
    DBMS_OUTPUT.PUT_LINE('letter_grade(NULL) = ' || NVL(reg_util_pkg.letter_grade(NULL), 'NULL') || '   (expected NULL)');
    DBMS_OUTPUT.PUT_LINE('round_score(87.3)  = ' || reg_util_pkg.round_score(87.3) || '   (expected 87.5)');
    DBMS_OUTPUT.PUT_LINE('round_score(78.2)  = ' || reg_util_pkg.round_score(78.2) || '   (expected 78)');
END;
/