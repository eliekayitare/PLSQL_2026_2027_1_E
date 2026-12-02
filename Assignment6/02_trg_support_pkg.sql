-- Assignment 6 - Phase 1: Trigger Support Package
-- Name: Ghislaine Isimbi
-- Student ID: 28036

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

    FUNCTION standard_message(p_code IN PLS_INTEGER)
        RETURN VARCHAR2
    IS
    BEGIN
        CASE p_code
            WHEN c_err_invalid_student THEN
                RETURN 'Invalid student email or status';
            WHEN c_err_student_not_active THEN
                RETURN 'Student is not active';
            WHEN c_err_course_full THEN
                RETURN 'Course is full';
            WHEN c_err_invalid_score THEN
                RETURN 'Score must be between 0 and 100';
            WHEN c_err_grade_change THEN
                RETURN 'Change the score to change the grade';
            WHEN c_err_course_in_use THEN
                RETURN 'Course still has enrollments';
            WHEN c_err_capacity_too_low THEN
                RETURN 'Capacity is below the active enrollment count';
            WHEN c_err_maintenance_mode THEN
                RETURN 'Enrollment maintenance mode is on';
            WHEN c_err_gpa_too_low THEN
                RETURN 'A 500-level course requires a GPA of at least 3.0';
            ELSE
                RETURN 'Unexpected registrar error';
        END CASE;
    END standard_message;

    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2
    ) IS
        v_message VARCHAR2(2048);
    BEGIN
        v_message := standard_message(p_code);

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

SELECT object_type, status
FROM user_objects
WHERE object_name = 'TRG_SUPPORT_PKG'
ORDER BY object_type;

-- Assignment 6 - Phase 1: Trigger Support Package
-- Name: Ghislaine Isimbi
-- Student ID: 28036  

--TESTING 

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

    FUNCTION standard_message(p_code IN PLS_INTEGER)
        RETURN VARCHAR2
    IS
    BEGIN
        CASE p_code
            WHEN c_err_invalid_student THEN
                RETURN 'Invalid student email or status';
            WHEN c_err_student_not_active THEN
                RETURN 'Student is not active';
            WHEN c_err_course_full THEN
                RETURN 'Course is full';
            WHEN c_err_invalid_score THEN
                RETURN 'Score must be between 0 and 100';
            WHEN c_err_grade_change THEN
                RETURN 'Change the score to change the grade';
            WHEN c_err_course_in_use THEN
                RETURN 'Course still has enrollments';
            WHEN c_err_capacity_too_low THEN
                RETURN 'Capacity is below the active enrollment count';
            WHEN c_err_maintenance_mode THEN
                RETURN 'Enrollment maintenance mode is on';
            WHEN c_err_gpa_too_low THEN
                RETURN 'A 500-level course requires a GPA of at least 3.0';
            ELSE
                RETURN 'Unexpected registrar error';
        END CASE;
    END standard_message;

    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2
    ) IS
        v_message VARCHAR2(2048);
    BEGIN
        v_message := standard_message(p_code);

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

SELECT object_type, status
FROM user_objects
WHERE object_name = 'TRG_SUPPORT_PKG'
ORDER BY object_type;