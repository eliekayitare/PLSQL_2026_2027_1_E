
-- ============================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA - TRIGGERS
-- Course: INSY 8311 - Database Development with PL/SQL
-- Phase 1: Trigger Support Package
-- Student: Emerance Himbazwe
-- Student ID: 28769
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- PHASE 1.1: PACKAGE SPECIFICATION
-- ============================================================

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

    PROCEDURE set_maintenance_mode(
        p_on IN BOOLEAN
    );

    FUNCTION is_maintenance_mode
        RETURN BOOLEAN;

END trg_support_pkg;
/

-- ============================================================
-- PHASE 1.2: PACKAGE BODY
-- ============================================================

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

    -- Private maintenance mode flag
    g_maintenance_mode BOOLEAN := FALSE;

    -- Private function for standard error messages
    FUNCTION build_error_message(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2
    )
    RETURN VARCHAR2
    IS
        v_message VARCHAR2(2000);
    BEGIN
        CASE p_code
            WHEN c_err_invalid_student THEN
                v_message := 'Invalid student';

            WHEN c_err_student_not_active THEN
                v_message := 'Student is not active';

            WHEN c_err_course_full THEN
                v_message := 'Course is full';

            WHEN c_err_invalid_score THEN
                v_message := 'Invalid score';

            WHEN c_err_grade_change THEN
                v_message := 'Grade cannot be changed independently';

            WHEN c_err_course_in_use THEN
                v_message := 'Course is in use';

            WHEN c_err_capacity_too_low THEN
                v_message := 'Course capacity is below active enrollment count';

            WHEN c_err_maintenance_mode THEN
                v_message := 'Maintenance mode is enabled';

            WHEN c_err_gpa_too_low THEN
                v_message := 'Student GPA is too low for this course';

            ELSE
                v_message := 'Unknown registrar error';
        END CASE;

        IF p_detail IS NOT NULL THEN
            v_message := v_message || ': ' || p_detail;
        END IF;

        RETURN v_message;
    END build_error_message;

    -- Raise standardized application errors
    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    )
    IS
    BEGIN
        RAISE_APPLICATION_ERROR(
            p_code,
            build_error_message(p_code, p_detail)
        );
    END raise_error;

    -- Enable or disable maintenance mode
    PROCEDURE set_maintenance_mode(
        p_on IN BOOLEAN
    )
    IS
    BEGIN
        g_maintenance_mode := p_on;
    END set_maintenance_mode;

    -- Return the current maintenance mode
    FUNCTION is_maintenance_mode
        RETURN BOOLEAN
    IS
    BEGIN
        RETURN g_maintenance_mode;
    END is_maintenance_mode;

END trg_support_pkg;
/

-- ============================================================
-- PHASE 1.3: VERIFY PACKAGE CREATION
-- ============================================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'TRG_SUPPORT_PKG'
ORDER BY OBJECT_TYPE;

-- ============================================================
-- PHASE 1.4: TEST STANDARDIZED APPLICATION ERRORS
-- ============================================================

BEGIN
    -- Test 1: Invalid student error
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Testing invalid student error'
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAIL: Invalid student error was not raised.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('SQLCODE: ' || SQLCODE);
            DBMS_OUTPUT.PUT_LINE('SQLERRM: ' || SQLERRM);

            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASS: Invalid student error raised correctly.'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'FAIL: Unexpected error code.'
                );
            END IF;
    END;

    -- Test 2: Course full error
    BEGIN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            'Testing course full error'
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAIL: Course full error was not raised.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('SQLCODE: ' || SQLCODE);
            DBMS_OUTPUT.PUT_LINE('SQLERRM: ' || SQLERRM);

            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASS: Course full error raised correctly.'
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'FAIL: Unexpected error code.'
                );
            END IF;
    END;
END;
/

-- ============================================================
-- PHASE 1.5: TEST MAINTENANCE MODE
-- ============================================================

BEGIN
    -- Check initial state
    IF trg_support_pkg.is_maintenance_mode() = FALSE THEN
        DBMS_OUTPUT.PUT_LINE(
            'PASS: Maintenance mode is initially OFF.'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'FAIL: Maintenance mode should initially be OFF.'
        );
    END IF;

    -- Enable maintenance mode
    trg_support_pkg.set_maintenance_mode(TRUE);

    IF trg_support_pkg.is_maintenance_mode() = TRUE THEN
        DBMS_OUTPUT.PUT_LINE(
            'PASS: Maintenance mode enabled successfully.'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'FAIL: Maintenance mode was not enabled.'
        );
    END IF;

    -- Disable maintenance mode
    trg_support_pkg.set_maintenance_mode(FALSE);

    IF trg_support_pkg.is_maintenance_mode() = FALSE THEN
        DBMS_OUTPUT.PUT_LINE(
            'PASS: Maintenance mode disabled successfully.'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'FAIL: Maintenance mode was not disabled.'
        );
    END IF;
END;
/

-- ============================================================
-- PHASE 1.6: TEST ASSIGNMENT 5 UTILITY FUNCTIONS
-- ============================================================

DECLARE
    v_rounded_score NUMBER;
    v_grade         VARCHAR2(10);
BEGIN
    -- Test ROUND_SCORE
    v_rounded_score := reg_util_pkg.round_score(87.3);

    DBMS_OUTPUT.PUT_LINE(
        'ROUND_SCORE(87.3) = ' || v_rounded_score
    );

    IF v_rounded_score = 87.5 THEN
        DBMS_OUTPUT.PUT_LINE(
            'PASS: Score rounded to the nearest 0.5.'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'FAIL: Unexpected rounded score.'
        );
    END IF;

    -- Test LETTER_GRADE
    v_grade := reg_util_pkg.letter_grade(87.5);

    DBMS_OUTPUT.PUT_LINE(
        'LETTER_GRADE(87.5) = ' || v_grade
    );

    IF v_grade = 'B' THEN
        DBMS_OUTPUT.PUT_LINE(
            'PASS: Correct letter grade returned.'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'FAIL: Unexpected letter grade.'
        );
    END IF;
END;
/

-- ============================================================
-- PHASE 1.7: FINAL PACKAGE VERIFICATION
-- ============================================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'TRG_SUPPORT_PKG'
ORDER BY OBJECT_TYPE;
