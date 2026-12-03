SET SERVEROUTPUT ON;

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

    PROCEDURE raise_error(p_code   IN PLS_INTEGER,
                          p_detail IN VARCHAR2 DEFAULT NULL);

    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);

    FUNCTION is_maintenance_mode RETURN BOOLEAN;
END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS
    g_maintenance BOOLEAN := FALSE;

    FUNCTION error_text(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE p_code
                   WHEN c_err_invalid_student    THEN 'Invalid student data'
                   WHEN c_err_student_not_active THEN 'Student is not Active'
                   WHEN c_err_course_full        THEN 'Course is full'
                   WHEN c_err_invalid_score      THEN 'Invalid score'
                   WHEN c_err_grade_change       THEN 'Grade cannot be changed on its own'
                   WHEN c_err_course_in_use      THEN 'Course is in use'
                   WHEN c_err_capacity_too_low   THEN 'Capacity is below the current Active enrollments'
                   WHEN c_err_maintenance_mode   THEN 'Maintenance mode is on'
                   WHEN c_err_gpa_too_low        THEN 'GPA is too low for a 500-level course'
                   ELSE 'Unknown error'
               END;
    END error_text;

    PROCEDURE raise_error(p_code   IN PLS_INTEGER,
                          p_detail IN VARCHAR2 DEFAULT NULL) IS
    BEGIN
        RAISE_APPLICATION_ERROR(p_code,
            SUBSTR(error_text(p_code) || CASE WHEN p_detail IS NOT NULL THEN ': ' || p_detail END, 1, 2000));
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

SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_name = 'TRG_SUPPORT_PKG'
 ORDER BY object_type;

SELECT name, type, line, text
  FROM user_errors
 WHERE name = 'TRG_SUPPORT_PKG';

BEGIN
    DBMS_OUTPUT.PUT_LINE('--- raise_error tests ---');

    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'CS202 has 25 of 25 seats taken');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('SQLCODE : ' || SQLCODE);
            DBMS_OUTPUT.PUT_LINE('SQLERRM : ' || SQLERRM);
            DBMS_OUTPUT.PUT_LINE(CASE WHEN SQLCODE = trg_support_pkg.c_err_course_full THEN 'PASS' ELSE 'FAIL' END);
    END;

    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('SQLCODE : ' || SQLCODE);
            DBMS_OUTPUT.PUT_LINE('SQLERRM : ' || SQLERRM);
            DBMS_OUTPUT.PUT_LINE(CASE WHEN SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN 'PASS' ELSE 'FAIL' END);
    END;

    DBMS_OUTPUT.PUT_LINE('--- maintenance mode tests ---');
    DBMS_OUTPUT.PUT_LINE('At start : ' ||
        CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON - FAIL' ELSE 'OFF - PASS' END);
    trg_support_pkg.set_maintenance_mode(TRUE);
    DBMS_OUTPUT.PUT_LINE('After ON : ' ||
        CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON - PASS' ELSE 'OFF - FAIL' END);
    trg_support_pkg.set_maintenance_mode(FALSE);
    DBMS_OUTPUT.PUT_LINE('After OFF: ' ||
        CASE WHEN trg_support_pkg.is_maintenance_mode THEN 'ON - FAIL' ELSE 'OFF - PASS' END);

    DBMS_OUTPUT.PUT_LINE('--- Assignment 5 helpers ---');
    DBMS_OUTPUT.PUT_LINE('letter_grade(89.99) = ' || reg_util_pkg.letter_grade(89.99) ||
        CASE WHEN reg_util_pkg.letter_grade(89.99) = 'B' THEN ' - PASS' ELSE ' - FAIL' END);
    DBMS_OUTPUT.PUT_LINE('letter_grade(90)    = ' || reg_util_pkg.letter_grade(90) ||
        CASE WHEN reg_util_pkg.letter_grade(90) = 'A' THEN ' - PASS' ELSE ' - FAIL' END);
    DBMS_OUTPUT.PUT_LINE('round_score(87.3)   = ' || reg_util_pkg.round_score(87.3) ||
        CASE WHEN reg_util_pkg.round_score(87.3) = 87.5 THEN ' - PASS' ELSE ' - FAIL' END);
END;
/
