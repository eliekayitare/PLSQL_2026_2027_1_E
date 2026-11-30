-- =============================================================
-- Assignment 6 | Phase 1 : trg_support_pkg
-- Author : [Your Name] | ID: [Your ID]
-- =============================================================

CREATE OR REPLACE PACKAGE trg_support_pkg AS
    -- Error codes (one per error in the rules table)
    c_err_invalid_student    CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active CONSTANT PLS_INTEGER := -20102;
    c_err_course_full        CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score      CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change       CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use      CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low   CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode   CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low        CONSTANT PLS_INTEGER := -20109;

    PROCEDURE raise_error(p_code   IN PLS_INTEGER,
                          p_detail IN VARCHAR2 DEFAULT NULL);

    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);

    FUNCTION is_maintenance_mode RETURN BOOLEAN;
END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

    -- Private flag: can only be changed through set_maintenance_mode
    g_maintenance BOOLEAN := FALSE;

    -- Private: standard text for each error code
    FUNCTION error_text(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE p_code
                   WHEN c_err_invalid_student    THEN 'Invalid student data'
                   WHEN c_err_student_not_active THEN 'Student is not active'
                   WHEN c_err_course_full        THEN 'Course is full'
                   WHEN c_err_invalid_score      THEN 'Invalid score'
                   WHEN c_err_grade_change       THEN 'Grade cannot be changed directly'
                   WHEN c_err_course_in_use      THEN 'Course is in use'
                   WHEN c_err_capacity_too_low   THEN 'Capacity too low'
                   WHEN c_err_maintenance_mode   THEN 'Maintenance mode is on'
                   WHEN c_err_gpa_too_low        THEN 'GPA too low for this course'
                   ELSE 'Unknown error'
               END;
    END error_text;

    PROCEDURE raise_error(p_code   IN PLS_INTEGER,
                          p_detail IN VARCHAR2 DEFAULT NULL) IS
    BEGIN
        -- Oracle itself puts "ORA-<code>: " in front of this text
        RAISE_APPLICATION_ERROR(
            p_code,
            error_text(p_code) || CASE WHEN p_detail IS NOT NULL
                                       THEN ': ' || p_detail
                                  END);
    END raise_error;

    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN) IS
    BEGIN
        g_maintenance := NVL(p_on, FALSE);
    END set_maintenance_mode;

    FUNCTION is_maintenance_mode RETURN BOOLEAN IS
    BEGIN
        RETURN g_maintenance;
    END is_maintenance_mode;

END trg_support_pkg;
/

-- -------------------------------------------------------------
-- Package test (before any trigger exists)
-- -------------------------------------------------------------
SET SERVEROUTPUT ON SIZE UNLIMITED

BEGIN
    -- raise_error with code 1
    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                    'CS202 has 25 of 25 seats taken');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE || ' | ' || SQLERRM);
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('PASS: c_err_course_full');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: c_err_course_full');
            END IF;
    END;

    -- raise_error with code 2 (no detail)
    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE || ' | ' || SQLERRM);
            IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE('PASS: c_err_maintenance_mode');
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: c_err_maintenance_mode');
            END IF;
    END;

    -- Assignment 5 helpers still work
    DBMS_OUTPUT.PUT_LINE('letter_grade(95)  = ' || reg_util_pkg.letter_grade(95));
    DBMS_OUTPUT.PUT_LINE('letter_grade(80)  = ' || reg_util_pkg.letter_grade(80));
    DBMS_OUTPUT.PUT_LINE('letter_grade(72)  = ' || reg_util_pkg.letter_grade(72));
    DBMS_OUTPUT.PUT_LINE('letter_grade(65)  = ' || reg_util_pkg.letter_grade(65));
    DBMS_OUTPUT.PUT_LINE('letter_grade(59.5)= ' || reg_util_pkg.letter_grade(59.5));
    DBMS_OUTPUT.PUT_LINE('round_score(87.3) = ' || reg_util_pkg.round_score(87.3));
    DBMS_OUTPUT.PUT_LINE('round_score(87.8) = ' || reg_util_pkg.round_score(87.8));
    DBMS_OUTPUT.PUT_LINE('round_score(87.2) = ' || reg_util_pkg.round_score(87.2));
END;
/
