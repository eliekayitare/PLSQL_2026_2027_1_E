
-- ============================================================
-- INSY 8311 - DATABASE DEVELOPMENT WITH PL/SQL
-- ASSIGNMENT 6 - GUARDING REGISTRAR DATA: TRIGGERS
-- PHASE 1 - TRIGGER SUPPORT PACKAGE
--
-- Author: ISARO ROXANE
-- Student ID: 28762
--
-- Purpose:
-- Centralize trigger error codes, error handling,
-- and maintenance mode control.
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- 1. PACKAGE SPECIFICATION
-- ============================================================

CREATE OR REPLACE PACKAGE trg_support_pkg AS

    -- Centralized error codes
    c_err_invalid_student       CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active    CONSTANT PLS_INTEGER := -20102;
    c_err_course_full           CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score         CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change          CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use         CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low      CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode      CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low           CONSTANT PLS_INTEGER := -20109;

    -- Standardized application error procedure
    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    );

    -- Maintenance mode control
    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);

    FUNCTION is_maintenance_mode RETURN BOOLEAN;

END trg_support_pkg;
/

-- ============================================================
-- 2. PACKAGE BODY
-- ============================================================

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

    -- Private maintenance mode flag
    g_maintenance_mode BOOLEAN := FALSE;

    -- Private function for error messages
    FUNCTION error_message(
        p_code IN PLS_INTEGER
    ) RETURN VARCHAR2
    IS
    BEGIN
        CASE p_code
            WHEN c_err_invalid_student THEN
                RETURN 'Invalid student information';

            WHEN c_err_student_not_active THEN
                RETURN 'Student is not active';

            WHEN c_err_course_full THEN
                RETURN 'Course capacity exceeded';

            WHEN c_err_invalid_score THEN
                RETURN 'Score must be between 0 and 100';

            WHEN c_err_grade_change THEN
                RETURN 'Grade cannot be changed directly';

            WHEN c_err_course_in_use THEN
                RETURN 'Course cannot be deleted because it has enrollments';

            WHEN c_err_capacity_too_low THEN
                RETURN 'Course capacity cannot be lower than active enrollments';

            WHEN c_err_maintenance_mode THEN
                RETURN 'Registrar system is in maintenance mode';

            WHEN c_err_gpa_too_low THEN
                RETURN 'Student GPA is too low for this course';

            ELSE
                RETURN 'Unknown registrar trigger error';
        END CASE;
    END error_message;


    -- Raise standardized application errors
    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    )
    IS
        v_message VARCHAR2(2000);
    BEGIN
        v_message := error_message(p_code);

        IF p_detail IS NOT NULL THEN
            v_message := v_message || ': ' || p_detail;
        END IF;

        RAISE_APPLICATION_ERROR(p_code, v_message);
    END raise_error;


    -- Turn maintenance mode ON or OFF
    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN)
    IS
    BEGIN
        g_maintenance_mode := p_on;
    END set_maintenance_mode;


    -- Check maintenance mode
    FUNCTION is_maintenance_mode RETURN BOOLEAN
    IS
    BEGIN
        RETURN g_maintenance_mode;
    END is_maintenance_mode;

END trg_support_pkg;
/

-- ============================================================
-- 3. PACKAGE COMPILATION VALIDATION
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT PHASE 1 - PACKAGE COMPILATION VALIDATION
PROMPT ==========================================

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'TRG_SUPPORT_PKG'
ORDER BY object_type;

SELECT name, type, line, position, text
FROM user_errors
WHERE name = 'TRG_SUPPORT_PKG'
ORDER BY sequence;

-- ============================================================
-- 4. TEST INVALID STUDENT ERROR
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT TEST 1 - INVALID STUDENT ERROR
PROMPT ==========================================

BEGIN
    trg_support_pkg.raise_error(
        trg_support_pkg.c_err_invalid_student,
        'Testing invalid student'
    );

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
            DBMS_OUTPUT.PUT_LINE('PASS - Invalid student error');
            DBMS_OUTPUT.PUT_LINE(SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL - ' || SQLERRM);
        END IF;
END;
/

-- ============================================================
-- 5. TEST INVALID SCORE ERROR
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT TEST 2 - INVALID SCORE ERROR
PROMPT ==========================================

BEGIN
    trg_support_pkg.raise_error(
        trg_support_pkg.c_err_invalid_score,
        'Testing invalid score'
    );

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
            DBMS_OUTPUT.PUT_LINE('PASS - Invalid score error');
            DBMS_OUTPUT.PUT_LINE(SQLERRM);
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL - ' || SQLERRM);
        END IF;
END;
/

-- ============================================================
-- 6. TEST MAINTENANCE MODE
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT TEST 3 - MAINTENANCE MODE
PROMPT ==========================================

BEGIN
    -- Check initial state
    IF trg_support_pkg.is_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE('Initial maintenance mode: ON');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Initial maintenance mode: OFF');
    END IF;

    -- Turn maintenance mode ON
    trg_support_pkg.set_maintenance_mode(TRUE);

    IF trg_support_pkg.is_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE('PASS - Maintenance mode switched ON');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL - Maintenance mode did not switch ON');
    END IF;

    -- Turn maintenance mode OFF
    trg_support_pkg.set_maintenance_mode(FALSE);

    IF NOT trg_support_pkg.is_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE('PASS - Maintenance mode switched OFF');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL - Maintenance mode did not switch OFF');
    END IF;
END;
/

-- ============================================================
-- 7. TEST EXISTING REG_UTIL_PKG
-- ============================================================

PROMPT
PROMPT ==========================================
PROMPT PHASE 1 - REG_UTIL_PKG VALIDATION
PROMPT ==========================================

SELECT
    87.3 AS original_score,
    reg_util_pkg.round_score(87.3) AS rounded_score,
    reg_util_pkg.letter_grade(87.3) AS letter_grade
FROM dual;

-- ============================================================
-- END OF PHASE 1
-- ============================================================
