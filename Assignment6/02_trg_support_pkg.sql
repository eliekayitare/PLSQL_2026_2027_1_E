-- ============================================================================
-- Assignment 6 - Phase 1: trg_support_pkg (Error Codes and Maintenance Mode)
-- Author : Bintou Adam Abakar  ID: 28878
-- ============================================================================

CREATE OR REPLACE PACKAGE trg_support_pkg AS
    -- Error code constants
    c_err_invalid_student    CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active CONSTANT PLS_INTEGER := -20102;
    c_err_course_full        CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score      CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change       CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use      CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low   CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode   CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low        CONSTANT PLS_INTEGER := -20109;

    -- Purpose : Raise a standardized application error using one of the package constants.
    -- Params  : p_code (IN PLS_INTEGER), p_detail (IN VARCHAR2 DEFAULT NULL)
    -- Rules   : R1-R11 error standardization
    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    );

    -- Purpose : Enable or disable maintenance mode for ENROLLMENTS.
    -- Params  : p_on (IN BOOLEAN)
    -- Rules   : R10
    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);

    -- Purpose : Return whether maintenance mode is currently enabled.
    -- Params  : none
    -- Rules   : R10
    FUNCTION is_maintenance_mode RETURN BOOLEAN;
END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS
    g_maintenance_mode BOOLEAN := FALSE;

    -- Private helper: returns standard message text for a given error code
    FUNCTION error_message(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        CASE p_code
            WHEN c_err_invalid_student THEN
                RETURN 'Invalid student data (name formatting, e-mail format, or status)';
            WHEN c_err_student_not_active THEN
                RETURN 'Student is not Active';
            WHEN c_err_course_full THEN
                RETURN 'Course is full';
            WHEN c_err_invalid_score THEN
                RETURN 'Score must be between 0 and 100';
            WHEN c_err_grade_change THEN
                RETURN 'Grade cannot be modified directly without updating score';
            WHEN c_err_course_in_use THEN
                RETURN 'Course cannot be deleted because enrollments exist';
            WHEN c_err_capacity_too_low THEN
                RETURN 'New max_students cannot be lower than current Active enrollments';
            WHEN c_err_maintenance_mode THEN
                RETURN 'ENROLLMENTS is currently in maintenance mode';
            WHEN c_err_gpa_too_low THEN
                RETURN 'GPA is below the minimum required for this course';
            ELSE
                RETURN 'Registrar trigger error';
        END CASE;
    END error_message;

    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    ) IS
        v_msg VARCHAR2(500);
    BEGIN
        v_msg := error_message(p_code);
        IF p_detail IS NOT NULL THEN
            v_msg := v_msg || ': ' || p_detail;
        END IF;
        RAISE_APPLICATION_ERROR(p_code, v_msg, TRUE);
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