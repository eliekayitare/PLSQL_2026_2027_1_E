-- ===========================================
-- FILE    : 02_trg_support_pkg.sql
-- PHASE   : Phase 1 - Error Codes & Maintenance Mode
-- RULES   : R1 - R11
-- Author  : MUHIRE Daddy | ID: 29637
-- ===========================================

CREATE OR REPLACE PACKAGE trg_support_pkg AS
-- ===========================================
-- PACKAGE : trg_support_pkg (SPEC)
-- PHASE   : Phase 1 - Error Codes & Maintenance Mode
-- RULES   : R1 - R11
-- Author  : MUHIRE Daddy | ID: 29637
-- ===========================================
    c_err_invalid_student    CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active CONSTANT PLS_INTEGER := -20102;
    c_err_course_full        CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score      CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change       CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use      CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low   CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode   CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low        CONSTANT PLS_INTEGER := -20109;

    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    );

    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);

    FUNCTION is_maintenance_mode RETURN BOOLEAN;
END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS
-- ===========================================
-- PACKAGE : trg_support_pkg (BODY)
-- PHASE   : Phase 1 - Error Codes & Maintenance Mode
-- RULES   : R1 - R11
-- Author  : MUHIRE Daddy | ID: 29637
-- ===========================================
    g_maintenance_mode BOOLEAN := FALSE;

    FUNCTION standard_message(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        CASE p_code
            WHEN c_err_invalid_student THEN
                RETURN 'Invalid student data';
            WHEN c_err_student_not_active THEN
                RETURN 'Student is not active';
            WHEN c_err_course_full THEN
                RETURN 'Course is full';
            WHEN c_err_invalid_score THEN
                RETURN 'Score must be between 0 and 100';
            WHEN c_err_grade_change THEN
                RETURN 'Grade cannot be changed directly without changing score';
            WHEN c_err_course_in_use THEN
                RETURN 'Course cannot be deleted while enrollments exist';
            WHEN c_err_capacity_too_low THEN
                RETURN 'Course capacity cannot be lower than active enrollments';
            WHEN c_err_maintenance_mode THEN
                RETURN 'Enrollments are locked during maintenance mode';
            WHEN c_err_gpa_too_low THEN
                RETURN 'GPA is below minimum required for 500-level course';
            ELSE
                RETURN 'Registrar rule violation';
        END CASE;
    END standard_message;

    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    ) IS
        v_msg VARCHAR2(2000);
    BEGIN
        v_msg := standard_message(p_code);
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

SET SERVEROUTPUT ON
DECLARE
    PROCEDURE run_err_check(p_code IN PLS_INTEGER, p_detail IN VARCHAR2) IS
    BEGIN
        BEGIN
            trg_support_pkg.raise_error(p_code, p_detail);
        EXCEPTION
            WHEN OTHERS THEN
                DBMS_OUTPUT.PUT_LINE(
                    'Expected ' || p_code || ' | Got SQLCODE=' || SQLCODE ||
                    ' | SQLERRM=' || SQLERRM
                );
        END;
    END run_err_check;
BEGIN
    run_err_check(trg_support_pkg.c_err_course_full, 'CS202 has 25 of 25 seats taken');
    run_err_check(trg_support_pkg.c_err_gpa_too_low, 'Student GPA 2.40 < 3.00 for CS501');

    DBMS_OUTPUT.PUT_LINE(
        'round_score(87.3) = ' || reg_util_pkg.round_score(87.3) ||
        ' | letter_grade(87.5) = ' || reg_util_pkg.letter_grade(87.5)
    );
END;
/