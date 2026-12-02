SET SERVEROUTPUT ON;

CREATE OR REPLACE PACKAGE trg_support_pkg AS
    c_err_invalid_student CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active CONSTANT PLS_INTEGER := -20102;
    c_err_course_full CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low CONSTANT PLS_INTEGER := -20109;

    PROCEDURE raise_error(
        p_code IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    );

    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);

    FUNCTION is_maintenance_mode RETURN BOOLEAN;
END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

    g_maintenance_mode BOOLEAN := FALSE;

    FUNCTION error_message(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        CASE p_code
            WHEN c_err_invalid_student THEN
                RETURN 'Invalid student data';
            WHEN c_err_student_not_active THEN
                RETURN 'Student is not Active';
            WHEN c_err_course_full THEN
                RETURN 'Course is full';
            WHEN c_err_invalid_score THEN
                RETURN 'Score must be between 0 and 100';
            WHEN c_err_grade_change THEN
                RETURN 'Grade cannot be changed without changing score';
            WHEN c_err_course_in_use THEN
                RETURN 'Course cannot be deleted because enrollments exist';
            WHEN c_err_capacity_too_low THEN
                RETURN 'Course capacity cannot be lower than active enrollments';
            WHEN c_err_maintenance_mode THEN
                RETURN 'Registrar is in maintenance mode';
            WHEN c_err_gpa_too_low THEN
                RETURN 'GPA must be at least 3.0 for 500-level courses';
            ELSE
                RETURN 'Unknown registrar validation error';
        END CASE;
    END error_message;

    PROCEDURE raise_error(
        p_code IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    ) IS
        v_message VARCHAR2(4000);
    BEGIN
        v_message := 'ORA-' || ABS(p_code) || ': ' || error_message(p_code);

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

DECLARE
BEGIN
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Test invalid student'
        );
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('PASS: invalid student error code');
                DBMS_OUTPUT.PUT_LINE(SQLCODE || ' ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLCODE || ' ' || SQLERRM);
            END IF;
    END;

    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'Test course CS202'
        );
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('PASS: course full error code');
                DBMS_OUTPUT.PUT_LINE(SQLCODE || ' ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: ' || SQLCODE || ' ' || SQLERRM);
            END IF;
    END;
END;
/

BEGIN
    IF reg_util_pkg.letter_grade(92) = 'A'
       AND reg_util_pkg.round_score(87.3) = 87.5 THEN
        DBMS_OUTPUT.PUT_LINE('PASS: REG_UTIL_PKG functions');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: REG_UTIL_PKG functions');
    END IF;
END;
/

BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);

    IF trg_support_pkg.is_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE('PASS: maintenance mode ON');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: maintenance mode ON');
    END IF;

    trg_support_pkg.set_maintenance_mode(FALSE);

    IF NOT trg_support_pkg.is_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE('PASS: maintenance mode OFF');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: maintenance mode OFF');
    END IF;
END;
/

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'TRG_SUPPORT_PKG'
ORDER BY object_type;
