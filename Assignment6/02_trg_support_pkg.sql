
-- =========================================================
-- AUCA - PL/SQL ASSIGNMENT 6
-- PHASE 1: TRIGGER SUPPORT PACKAGE
-- Student: Uwanyana Ornella
-- Student ID: 29204
-- Purpose: Centralized trigger errors and maintenance mode
-- =========================================================

CREATE OR REPLACE PACKAGE trg_support_pkg AS

    -- Error constants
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

    FUNCTION error_message(p_code IN PLS_INTEGER)
    RETURN VARCHAR2 IS
    BEGIN
        CASE p_code
            WHEN c_err_invalid_student THEN
                RETURN 'Invalid student information';
            WHEN c_err_student_not_active THEN
                RETURN 'Student is not active';
            WHEN c_err_course_full THEN
                RETURN 'Course is full';
            WHEN c_err_invalid_score THEN
                RETURN 'Invalid score: must be between 0 and 100';
            WHEN c_err_grade_change THEN
                RETURN 'Grade cannot be changed without changing score';
            WHEN c_err_course_in_use THEN
                RETURN 'Course cannot be deleted because it has enrollments';
            WHEN c_err_capacity_too_low THEN
                RETURN 'Course capacity is below active enrollments';
            WHEN c_err_maintenance_mode THEN
                RETURN 'Enrollment changes are blocked during maintenance';
            WHEN c_err_gpa_too_low THEN
                RETURN 'Student GPA must be at least 3.0 for 500-level courses';
            ELSE
                RETURN 'Unknown application error';
        END CASE;
    END error_message;

    PROCEDURE raise_error(
        p_code IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    ) IS
        v_message VARCHAR2(2000);
    BEGIN
        v_message := 'ORA' || TO_CHAR(p_code) || ': ' ||
                     error_message(p_code);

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

-- =========================================================
-- CHECK PACKAGE COMPILATION
-- =========================================================

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'TRG_SUPPORT_PKG'
ORDER BY object_type;

-- =========================================================
-- TEST 1: INVALID STUDENT ERROR
-- =========================================================

SET SERVEROUTPUT ON;

BEGIN
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Testing invalid student'
        );
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('TEST 1 SQLCODE: ' || SQLCODE);
            DBMS_OUTPUT.PUT_LINE(SQLERRM);

            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('TEST 1: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('TEST 1: FAIL');
            END IF;
    END;

    -- TEST 2: COURSE FULL ERROR

    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'Testing course capacity'
        );
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('TEST 2 SQLCODE: ' || SQLCODE);
            DBMS_OUTPUT.PUT_LINE(SQLERRM);

            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('TEST 2: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('TEST 2: FAIL');
            END IF;
    END;

    -- TEST ASSIGNMENT 5 FUNCTIONS

    DBMS_OUTPUT.PUT_LINE(
        'Letter grade for 90: ' ||
        reg_util_pkg.letter_grade(90)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Rounded score for 87.3: ' ||
        reg_util_pkg.round_score(87.3)
    );

END;
/
