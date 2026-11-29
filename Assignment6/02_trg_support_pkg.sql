SET SERVEROUTPUT ON;

-- ==========================================
-- PHASE 1 - TRG_SUPPORT_PKG
-- ==========================================

-- ============================================================
-- 1. PACKAGE SPECIFICATION
-- ============================================================

CREATE OR REPLACE PACKAGE trg_support_pkg IS

    c_err_invalid_student     CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active  CONSTANT PLS_INTEGER := -20102;
    c_err_course_full         CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score       CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change        CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use       CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low    CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode    CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low         CONSTANT PLS_INTEGER := -20109;

    -- Raise a standard application error
    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    );

    PROCEDURE set_maintenance_mode(
        p_on IN BOOLEAN
    );

    FUNCTION is_maintenance_mode
        RETURN BOOLEAN;

END trg_support_pkg;
/

-- ============================================================
-- 2. PACKAGE BODY
-- ============================================================

CREATE OR REPLACE PACKAGE BODY trg_support_pkg IS

    g_maintenance_mode BOOLEAN := FALSE;

    FUNCTION get_error_message(
        p_code IN PLS_INTEGER
    )
    RETURN VARCHAR2
    IS
    BEGIN
        CASE p_code
            WHEN c_err_invalid_student THEN
                RETURN 'Invalid student information';

            WHEN c_err_student_not_active THEN
                RETURN 'Student is not Active';

            WHEN c_err_course_full THEN
                RETURN 'Course is full';

            WHEN c_err_invalid_score THEN
                RETURN 'Invalid score';

            WHEN c_err_grade_change THEN
                RETURN 'Grade cannot be changed without changing the score';

            WHEN c_err_course_in_use THEN
                RETURN 'Course cannot be deleted because it has enrollments';

            WHEN c_err_capacity_too_low THEN
                RETURN 'Course capacity cannot be lower than its Active enrollments';

            WHEN c_err_maintenance_mode THEN
                RETURN 'Registrar maintenance mode is enabled';

            WHEN c_err_gpa_too_low THEN
                RETURN 'Student GPA is too low for this 500-level course';

            ELSE
                RETURN 'Unknown registrar error';
        END CASE;
    END get_error_message;


    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    )
    IS
        v_message VARCHAR2(2000);
    BEGIN
        v_message := get_error_message(p_code);

        IF p_detail IS NOT NULL THEN
            v_message := v_message || ': ' || p_detail;
        END IF;

        RAISE_APPLICATION_ERROR(p_code, v_message);
    END raise_error;


    PROCEDURE set_maintenance_mode(
        p_on IN BOOLEAN
    )
    IS
    BEGIN
        g_maintenance_mode := p_on;
    END set_maintenance_mode;


    FUNCTION is_maintenance_mode
        RETURN BOOLEAN
    IS
    BEGIN
        RETURN g_maintenance_mode;
    END is_maintenance_mode;

END trg_support_pkg;
/

-- ============================================================
-- 3. CHECK PACKAGE COMPILATION
-- ============================================================

-- ==========================================
-- PACKAGE COMPILATION STATUS
-- ==========================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'TRG_SUPPORT_PKG'
ORDER BY OBJECT_TYPE;


-- ==========================================
-- 4. TEST ERROR CODE 1
-- ==========================================

DECLARE
BEGIN
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'CS202 has 25 of 25 seats taken'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Course full error detected');
                DBMS_OUTPUT.PUT_LINE('SQLCODE: ' || SQLCODE);
                DBMS_OUTPUT.PUT_LINE('SQLERRM: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: Unexpected error');
                DBMS_OUTPUT.PUT_LINE('SQLERRM: ' || SQLERRM);
            END IF;
    END;
END;
/


-- ==========================================
-- 5. TEST ERROR CODE 2
-- ==========================================

DECLARE
BEGIN
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_score,
            'Score must be between 0 and 100'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('PASS: Invalid score error detected');
                DBMS_OUTPUT.PUT_LINE('SQLCODE: ' || SQLCODE);
                DBMS_OUTPUT.PUT_LINE('SQLERRM: ' || SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: Unexpected error');
                DBMS_OUTPUT.PUT_LINE('SQLERRM: ' || SQLERRM);
            END IF;
    END;
END;
/


-- ==========================================
-- 6. TEST ASSIGNMENT 5 UTILITY PACKAGE
-- ==========================================

BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'Letter grade for 89.9: ' ||
        reg_util_pkg.letter_grade(89.9)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Rounded score for 87.3: ' ||
        reg_util_pkg.round_score(87.3)
    );
END;
/


-- ==========================================
-- 7. TEST MAINTENANCE MODE
-- ==========================================

DECLARE
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE('FAIL: Maintenance mode should start OFF');
    ELSE
        DBMS_OUTPUT.PUT_LINE('PASS: Maintenance mode starts OFF');
    END IF;

    trg_support_pkg.set_maintenance_mode(TRUE);

    IF trg_support_pkg.is_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE('PASS: Maintenance mode switched ON');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: Maintenance mode did not switch ON');
    END IF;

    trg_support_pkg.set_maintenance_mode(FALSE);

    IF NOT trg_support_pkg.is_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE('PASS: Maintenance mode switched OFF');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: Maintenance mode did not switch OFF');
    END IF;
END;
/

