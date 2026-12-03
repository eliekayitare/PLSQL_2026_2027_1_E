
-- =====================================================
-- AUCA REGISTRAR MODULE - ASSIGNMENT 6
-- PHASE 1: TRG_SUPPORT_PKG
-- Student: [Ishimwe vanessa]
-- Student ID: [27968]
-- =====================================================

SET SERVEROUTPUT ON;

-- =====================================================
-- TASK 1.1: PACKAGE SPECIFICATION
-- Error constants and public procedures/functions
-- =====================================================

CREATE OR REPLACE PACKAGE trg_support_pkg AS

    -- Error codes used by the triggers
    c_err_invalid_student    CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active CONSTANT PLS_INTEGER := -20102;
    c_err_course_full        CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score      CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change       CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use      CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low   CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode   CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low        CONSTANT PLS_INTEGER := -20109;

    -- Raises a standard application error
    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    );

    -- Controls maintenance mode
    PROCEDURE set_maintenance_mode(
        p_on IN BOOLEAN
    );

    -- Returns the current maintenance mode
    FUNCTION is_maintenance_mode
        RETURN BOOLEAN;

END trg_support_pkg;
/

-- =====================================================
-- TASK 1.2: PACKAGE BODY
-- Private error message function and maintenance flag
-- =====================================================

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

    -- Private maintenance mode variable
    g_maintenance_mode BOOLEAN := FALSE;

    -- Private function for standard error messages
    FUNCTION get_error_message(
        p_code IN PLS_INTEGER
    ) RETURN VARCHAR2
    IS
    BEGIN
        CASE p_code
            WHEN c_err_invalid_student THEN
                RETURN 'Invalid student details';

            WHEN c_err_student_not_active THEN
                RETURN 'Student is not Active';

            WHEN c_err_course_full THEN
                RETURN 'Course is full';

            WHEN c_err_invalid_score THEN
                RETURN 'Invalid score: score must be between 0 and 100';

            WHEN c_err_grade_change THEN
                RETURN 'Grade cannot be changed without changing the score';

            WHEN c_err_course_in_use THEN
                RETURN 'Course cannot be deleted because it has enrollments';

            WHEN c_err_capacity_too_low THEN
                RETURN 'Course capacity cannot be lower than active enrollments';

            WHEN c_err_maintenance_mode THEN
                RETURN 'Registrar maintenance mode is ON';

            WHEN c_err_gpa_too_low THEN
                RETURN 'GPA is too low for a 500-level course';

            ELSE
                RETURN 'Unknown registrar error';
        END CASE;
    END get_error_message;


    -- Public procedure to raise standard errors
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


    -- Switch maintenance mode ON or OFF
    PROCEDURE set_maintenance_mode(
        p_on IN BOOLEAN
    )
    IS
    BEGIN
        g_maintenance_mode := p_on;

        IF p_on THEN
            DBMS_OUTPUT.PUT_LINE('Maintenance mode: ON');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Maintenance mode: OFF');
        END IF;
    END set_maintenance_mode;


    -- Check whether maintenance mode is active
    FUNCTION is_maintenance_mode
        RETURN BOOLEAN
    IS
    BEGIN
        RETURN g_maintenance_mode;
    END is_maintenance_mode;

END trg_support_pkg;
/

-- =====================================================
-- TASK 1.3: TEST PACKAGE COMPILATION
-- =====================================================

PROMPT
PROMPT =========================================
PROMPT PACKAGE COMPILATION STATUS
PROMPT =========================================

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_name = 'TRG_SUPPORT_PKG'
ORDER BY object_type;


-- =====================================================
-- TASK 1.4: TEST ERROR CODE 1
-- Student not active
-- =====================================================

PROMPT
PROMPT =========================================
PROMPT TEST 1 - STUDENT NOT ACTIVE
PROMPT =========================================

BEGIN
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student 1049'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE =
               trg_support_pkg.c_err_student_not_active THEN

                DBMS_OUTPUT.PUT_LINE('PASS: Correct error code raised');
                DBMS_OUTPUT.PUT_LINE('SQLCODE: ' || SQLCODE);
                DBMS_OUTPUT.PUT_LINE('SQLERRM: ' || SQLERRM);

            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: Unexpected error');
                DBMS_OUTPUT.PUT_LINE('SQLCODE: ' || SQLCODE);
                DBMS_OUTPUT.PUT_LINE('SQLERRM: ' || SQLERRM);
            END IF;
    END;
END;
/

-- =====================================================
-- TASK 1.5: TEST ERROR CODE 2
-- Course full
-- =====================================================

PROMPT
PROMPT =========================================
PROMPT TEST 2 - COURSE FULL
PROMPT =========================================

BEGIN
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'CS202 has reached its capacity'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE =
               trg_support_pkg.c_err_course_full THEN

                DBMS_OUTPUT.PUT_LINE('PASS: Correct error code raised');
                DBMS_OUTPUT.PUT_LINE('SQLCODE: ' || SQLCODE);
                DBMS_OUTPUT.PUT_LINE('SQLERRM: ' || SQLERRM);

            ELSE
                DBMS_OUTPUT.PUT_LINE('FAIL: Unexpected error');
                DBMS_OUTPUT.PUT_LINE('SQLCODE: ' || SQLCODE);
                DBMS_OUTPUT.PUT_LINE('SQLERRM: ' || SQLERRM);
            END IF;
    END;
END;
/

-- =====================================================
-- TASK 1.6: TEST ASSIGNMENT 5 UTILITY FUNCTIONS
-- =====================================================

PROMPT
PROMPT =========================================
PROMPT TEST ASSIGNMENT 5 UTILITY FUNCTIONS
PROMPT =========================================

BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'Rounded score: ' ||
        reg_util_pkg.round_score(87.3)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Letter grade: ' ||
        reg_util_pkg.letter_grade(87.5)
    );
END;
/

-- =====================================================
-- TASK 1.7: TEST MAINTENANCE MODE
-- =====================================================

PROMPT
PROMPT =========================================
PROMPT TEST MAINTENANCE MODE
PROMPT =========================================

BEGIN
    trg_support_pkg.set_maintenance_mode(TRUE);

    IF trg_support_pkg.is_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE('PASS: Maintenance mode is ON');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: Maintenance mode is OFF');
    END IF;

    trg_support_pkg.set_maintenance_mode(FALSE);

    IF NOT trg_support_pkg.is_maintenance_mode THEN
        DBMS_OUTPUT.PUT_LINE('PASS: Maintenance mode is OFF');
    ELSE
        DBMS_OUTPUT.PUT_LINE('FAIL: Maintenance mode is ON');
    END IF;
END;
/

-- =====================================================
-- END OF PHASE 1
-- =====================================================

PROMPT
PROMPT =========================================
PROMPT PHASE 1 SCRIPT COMPLETED
PROMPT =========================================
