-- ===========================================
-- PACKAGE : trg_support_pkg
-- Phase   : 1 - error codes and maintenance mode
-- Rules   : R10 (maintenance mode), error codes of R1 to R11
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
SET SERVEROUTPUT ON

CREATE OR REPLACE PACKAGE trg_support_pkg AS
    c_err_invalid_student   CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active CONSTANT PLS_INTEGER := -20102;
    c_err_course_full       CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score     CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change      CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use     CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low  CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode  CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low       CONSTANT PLS_INTEGER := -20109;

    PROCEDURE raise_error(p_code IN PLS_INTEGER, p_detail IN VARCHAR2 DEFAULT NULL);
    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);
    FUNCTION  is_maintenance_mode RETURN BOOLEAN;
END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS
    -- private flag: can only be changed through set_maintenance_mode
    g_maintenance BOOLEAN := FALSE;

    -- private: standard text of each error code
    FUNCTION error_text(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE p_code
                   WHEN c_err_invalid_student    THEN 'Invalid student data'
                   WHEN c_err_student_not_active THEN 'Student is not active'
                   WHEN c_err_course_full        THEN 'Course is full'
                   WHEN c_err_invalid_score      THEN 'Invalid score'
                   WHEN c_err_grade_change       THEN 'Grade cannot be changed directly'
                   WHEN c_err_course_in_use      THEN 'Course is in use'
                   WHEN c_err_capacity_too_low   THEN 'Capacity is too low'
                   WHEN c_err_maintenance_mode   THEN 'Maintenance mode is on'
                   WHEN c_err_gpa_too_low        THEN 'GPA is too low'
                   ELSE 'Unknown error'
               END;
    END error_text;

    PROCEDURE raise_error(p_code IN PLS_INTEGER, p_detail IN VARCHAR2 DEFAULT NULL) IS
    BEGIN
        RAISE_APPLICATION_ERROR(p_code,
            error_text(p_code) || CASE WHEN p_detail IS NOT NULL THEN ': ' || p_detail END);
    END raise_error;

    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN) IS
    BEGIN
        g_maintenance := p_on;
    END set_maintenance_mode;

    FUNCTION is_maintenance_mode RETURN BOOLEAN IS
    BEGIN
        RETURN g_maintenance;
    END is_maintenance_mode;
END trg_support_pkg;
/

-- Package test
BEGIN
    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'CS202 has 25 of 25 seats taken');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE || ' | SQLERRM = ' || SQLERRM);
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('Test 1: SQLCODE equals c_err_course_full - PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Test 1: FAIL');
            END IF;
    END;

    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low, 'GPA 2.90 is below 3.0');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('SQLCODE = ' || SQLCODE || ' | SQLERRM = ' || SQLERRM);
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('Test 2: SQLCODE equals c_err_gpa_too_low - PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Test 2: FAIL');
            END IF;
    END;

    DBMS_OUTPUT.PUT_LINE('letter_grade(95) = ' || reg_util_pkg.letter_grade(95));
    DBMS_OUTPUT.PUT_LINE('letter_grade(85) = ' || reg_util_pkg.letter_grade(85));
    DBMS_OUTPUT.PUT_LINE('letter_grade(72) = ' || reg_util_pkg.letter_grade(72));
    DBMS_OUTPUT.PUT_LINE('letter_grade(61) = ' || reg_util_pkg.letter_grade(61));
    DBMS_OUTPUT.PUT_LINE('letter_grade(40) = ' || reg_util_pkg.letter_grade(40));
    DBMS_OUTPUT.PUT_LINE('round_score(87.3) = ' || reg_util_pkg.round_score(87.3));
    DBMS_OUTPUT.PUT_LINE('round_score(87.8) = ' || reg_util_pkg.round_score(87.8));
END;
/
