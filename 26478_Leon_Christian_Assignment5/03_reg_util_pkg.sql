-- ============================================================================
-- PHASE 2: reg_util_pkg - Shared Functions and Overloading
-- Student: Leon Christian | ID: 26478
-- Assignment 5: Registrar Module 2.0 – Packages
-- ============================================================================

SET SERVEROUTPUT ON;

-- ===========================================
-- PACKAGE SPECIFICATION: reg_util_pkg
-- Purpose: Public shared functions usable from SQL and PL/SQL.
--          Includes overloading for student_name and seats_left.
-- Rules  : No DML allowed; all functions callable from SELECT.
-- Author : Leon Christian | ID: 26478
-- ===========================================
CREATE OR REPLACE PACKAGE reg_util_pkg IS
    -- Convert score to letter grade (R6)
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2;
    
    -- Round score to nearest 0.5 (R5)
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER;
    
    -- Get student full name by ID
    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2;
    
    -- OVERLOADED: Get student full name by first/last parts
    FUNCTION student_name(p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) RETURN VARCHAR2;
    
    -- Get seats left by course ID
    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER;
    
    -- OVERLOADED: Get seats left by course code (calls version 1 internally)
    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER;
    
    -- Format amount as RWF currency string
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2;
END reg_util_pkg;
/

-- ===========================================
-- PACKAGE BODY: reg_util_pkg
-- Implements all public functions with proper error handling.
-- ===========================================
CREATE OR REPLACE PACKAGE BODY reg_util_pkg IS

    -- ===========================================
    -- FUNCTION: letter_grade
    -- Purpose: Converts numeric score to letter grade per Rule R6.
    -- Returns: 'A', 'B', 'C', 'D', 'F', or NULL if input is NULL.
    -- ===========================================
    FUNCTION letter_grade(p_score IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        ELSIF p_score >= reg_constants_pkg.c_grade_a_min THEN
            RETURN 'A';
        ELSIF p_score >= reg_constants_pkg.c_grade_b_min THEN
            RETURN 'B';
        ELSIF p_score >= reg_constants_pkg.c_grade_c_min THEN
            RETURN 'C';
        ELSIF p_score >= reg_constants_pkg.c_grade_d_min THEN
            RETURN 'D';
        ELSE
            RETURN 'F';
        END IF;
    END letter_grade;

    -- ===========================================
    -- FUNCTION: round_score
    -- Purpose: Rounds score to nearest 0.5 per Rule R5.
    -- Uses ROUND(x * 2) / 2 technique for exact 0.5 rounding.
    -- ===========================================
    FUNCTION round_score(p_score IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_score IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN ROUND(p_score * 2) / 2;
    END round_score;

    -- ===========================================
    -- FUNCTION: student_name (Version 1 - by ID)
    -- Purpose: Returns full name for given student ID.
    -- Returns: 'First Last' or 'Unknown student' if not found.
    -- ===========================================
    FUNCTION student_name(p_student_id IN NUMBER) RETURN VARCHAR2 IS
        v_name VARCHAR2(61);
    BEGIN
        SELECT first_name || ' ' || last_name INTO v_name
        FROM students WHERE student_id = p_student_id;
        RETURN v_name;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'Unknown student';
    END student_name;

    -- ===========================================
    -- FUNCTION: student_name (Version 2 - by parts)
    -- Purpose: Builds trimmed, proper-case name from components.
    -- OVERLOAD NOTE: Oracle resolves this vs Version 1 by matching
    --                parameter count and types at compile time.
    --                Two versions both taking single NUMBER would
    --                cause PLS-00307 ambiguity error.
    -- ===========================================
    FUNCTION student_name(p_first_name IN VARCHAR2, p_last_name IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN INITCAP(TRIM(p_first_name)) || ' ' || INITCAP(TRIM(p_last_name));
    END student_name;

    -- ===========================================
    -- FUNCTION: seats_left (Version 1 - by course ID)
    -- Purpose: Calculates remaining active seats.
    -- Returns: max_students minus Active enrollments; NULL if course missing.
    -- ===========================================
    FUNCTION seats_left(p_course_id IN NUMBER) RETURN NUMBER IS
        v_max      courses.max_students%TYPE;
        v_active   NUMBER;
    BEGIN
        SELECT max_students INTO v_max 
        FROM courses WHERE course_id = p_course_id;
        
        SELECT COUNT(*) INTO v_active 
        FROM enrollments 
        WHERE course_id = p_course_id AND status = reg_constants_pkg.c_status_active;
        
        RETURN v_max - v_active;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- ===========================================
    -- FUNCTION: seats_left (Version 2 - by course code)
    -- Purpose: Finds course by code then calls Version 1.
    -- DESIGN: Reuses Version 1 logic instead of duplicating calculation.
    --         This ensures consistency if seat calculation changes.
    -- ===========================================
    FUNCTION seats_left(p_course_code IN VARCHAR2) RETURN NUMBER IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        SELECT course_id INTO v_course_id 
        FROM courses WHERE course_code = UPPER(TRIM(p_course_code));
        
        RETURN seats_left(v_course_id);  -- Calls Version 1
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END seats_left;

    -- ===========================================
    -- FUNCTION: format_rwf
    -- Purpose: Formats number as 'RWF X,XXX,XXX.XX' string.
    -- ===========================================
    FUNCTION format_rwf(p_amount IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_amount IS NULL THEN
            RETURN 'RWF 0.00';
        END IF;
        RETURN 'RWF ' || TO_CHAR(p_amount, 'FM999,999,999,990.00');
    END format_rwf;

END reg_util_pkg;
/

-- ===========================================
-- VERIFICATION QUERIES
-- Proves ALL functions work inside SELECT statements.
-- Tests both overloaded versions of student_name and seats_left.
-- ===========================================

-- Test letter_grade and round_score
SELECT DISTINCT 
    score, 
    reg_util_pkg.letter_grade(score) AS letter,
    reg_util_pkg.round_score(score) AS rounded
FROM enrollments 
WHERE score IS NOT NULL AND ROWNUM <= 5;

-- Test student_name overloading
SELECT 
    reg_util_pkg.student_name(1001) AS by_id,
    reg_util_pkg.student_name('john', 'DOE') AS by_parts
FROM dual;

-- Test seats_left overloading
SELECT 
    reg_util_pkg.seats_left(101) AS by_id,
    reg_util_pkg.seats_left('CS101') AS by_code
FROM dual;

-- Test format_rwf
-- SQL cannot reference package constants directly; use its configured rate here.
SELECT 
    reg_util_pkg.format_rwf(150000 * 14) AS sample_tuition
FROM dual;