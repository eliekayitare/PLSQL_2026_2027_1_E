-- ============================================================================
-- 02_trg_support_pkg.sql
-- Author : Iranzi Fidele | ID: 29604
-- Phase 1: trg_support_pkg Specification, Body, and Verification Block
-- ============================================================================

CREATE OR REPLACE PACKAGE trg_support_pkg AS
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
                RETURN 'Course has existing enrollments and cannot be deleted';
            WHEN c_err_capacity_too_low THEN
                RETURN 'New max_students is below current Active enrollments';
            WHEN c_err_maintenance_mode THEN
                RETURN 'ENROLLMENTS modifications are blocked during maintenance mode';
            WHEN c_err_gpa_too_low THEN
                RETURN 'GPA below 3.0 is required for 500-level courses';
            ELSE
                RETURN 'Registrar trigger error';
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
        IF p_on THEN
            g_maintenance_mode := TRUE;
        ELSE
            g_maintenance_mode := FALSE;
        END IF;
    END set_maintenance_mode;

    FUNCTION is_maintenance_mode RETURN BOOLEAN IS
    BEGIN
        RETURN g_maintenance_mode;
    END is_maintenance_mode;
END trg_support_pkg;
/







