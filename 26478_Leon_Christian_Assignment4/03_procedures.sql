-- ============================================================================
-- PHASE 2: Core Procedures
-- Student: Leon Christian | ID: 26478
-- Assignment 4: The AUCA Registrar Module
-- ============================================================================

SET SERVEROUTPUT ON;

-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose: Inserts one row into REGISTRAR_LOG using REGISTRAR_LOG_SEQ.
-- Params : p_action    IN registrar_log.action%TYPE
--          p_student_id IN registrar_log.student_id%TYPE DEFAULT NULL
--          p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL
--          p_details    IN registrar_log.details%TYPE DEFAULT NULL
-- Rules  : R8 (Every change must be logged)
-- Author : Leon Christian | ID: 26478
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action(
    p_action    IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE DEFAULT NULL,
    p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE DEFAULT NULL
) IS
BEGIN
    INSERT INTO registrar_log (log_id, action, student_id, course_id, details, logged_by, logged_at)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details, USER, SYSDATE);
END pr_log_action;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose: Rounds a score to the nearest 0.5 (e.g., 87.3 -> 87.5).
-- Params : p_score IN OUT NUMBER
-- Rules  : R5 (Score rounded to nearest 0.5 before storage)
-- Author : Leon Christian | ID: 26478
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score(p_score IN OUT NUMBER) IS
BEGIN
    -- ROUND(x * 2) / 2 rounds to nearest 0.5
    p_score := ROUND(p_score * 2) / 2;
END pr_round_score;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose: Validates and processes a new enrollment request.
-- Params : p_student_id IN enrollments.student_id%TYPE
--          p_course_id  IN enrollments.course_id%TYPE
--          p_message    OUT VARCHAR2
-- Rules  : R1, R2, R3, R4, R8
-- Author : Leon Christian | ID: 26478
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student(
    p_student_id IN enrollments.student_id%TYPE,
    p_course_id  IN enrollments.course_id%TYPE,
    p_message    OUT VARCHAR2
) IS
    v_check_result VARCHAR2(50);
    v_student_name VARCHAR2(61);
    v_course_code  courses.course_code%TYPE;
BEGIN
    -- Step 1: Validate using helper function
    v_check_result := fn_can_enroll(p_student_id, p_course_id);
    
    IF v_check_result = 'OK' THEN
        -- Get names for logging and message
        v_student_name := fn_student_name(p_student_id);
        SELECT course_code INTO v_course_code FROM courses WHERE course_id = p_course_id;
        
        -- Insert enrollment with default values
        -- FIXED: Using ENROLLMENT_DATE as seen in your actual database schema
        INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
        VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE, 'Active');
        
        -- Log successful enrollment (R8)
        pr_log_action('ENROLL', p_student_id, p_course_id, 'Enrolled via registrar module');
        
        p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code;
    ELSE
        -- Log rejected enrollment (R8)
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, 'Reason: ' || v_check_result);
        
        p_message := 'Rejected: ' || v_check_result;
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        p_message := 'Error during enrollment: ' || SQLERRM;
END pr_enroll_student;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose: Validates, rounds, and records a student's score.
-- Params : p_enrollment_id IN enrollments.enrollment_id%TYPE
--          p_score         IN enrollments.score%TYPE
--          p_message       OUT VARCHAR2
-- Rules  : R5, R6, R8
-- Author : Leon Christian | ID: 26478
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score(
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score         IN enrollments.score%TYPE,
    p_message       OUT VARCHAR2
) IS
    v_old_score    enrollments.score%TYPE;
    v_new_score    NUMBER;
    v_letter_grade VARCHAR2(2);
    v_rows_updated NUMBER;
BEGIN
    -- Validate score range (R5)
    IF p_score < 0 OR p_score > 100 THEN
        pr_log_action('SCORE_REJECTED', NULL, NULL, 
            'Invalid score ' || p_score || ' for enrollment ' || p_enrollment_id);
        p_message := 'Rejected: Score must be between 0 and 100';
        RETURN;
    END IF;
    
    -- Get old score for logging
    BEGIN
        SELECT score INTO v_old_score 
        FROM enrollments WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            pr_log_action('SCORE_REJECTED', NULL, NULL, 
                'Enrollment ' || p_enrollment_id || ' not found');
            p_message := 'Rejected: Enrollment not found';
            RETURN;
    END;
    
    -- Round score (R5)
    v_new_score := p_score;
    pr_round_score(v_new_score);
    
    -- Calculate letter grade (R6)
    v_letter_grade := fn_letter_grade(v_new_score);
    
    -- Update enrollment
    UPDATE enrollments 
    SET score = v_new_score, grade = v_letter_grade
    WHERE enrollment_id = p_enrollment_id;
    
    v_rows_updated := SQL%ROWCOUNT;
    
    IF v_rows_updated = 0 THEN
        pr_log_action('SCORE_REJECTED', NULL, NULL, 
            'Update failed for enrollment ' || p_enrollment_id);
        p_message := 'Rejected: Update failed';
    ELSE
        -- Log successful score update (R8)
        pr_log_action('SCORE', NULL, NULL, 
            'Enrollment ' || p_enrollment_id || ': ' || NVL(TO_CHAR(v_old_score), 'NULL') || 
            ' -> ' || v_new_score || ' (' || v_letter_grade || ')');
        
        p_message := 'Score saved: ' || v_new_score || ' (' || v_letter_grade || ')';
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        p_message := 'Error recording score: ' || SQLERRM;
END pr_record_score;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose: Recalculates and updates a student's GPA based on graded scores.
-- Params : p_student_id IN students.student_id%TYPE
--          p_old_gpa    OUT students.gpa%TYPE
--          p_new_gpa    OUT students.gpa%TYPE
-- Rules  : R7, R8
-- Author : Leon Christian | ID: 26478
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa(
    p_student_id IN students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
) IS
    v_calculated_avg NUMBER;
    v_current_gpa    students.gpa%TYPE;
BEGIN
    -- Get current stored GPA
    SELECT gpa INTO v_current_gpa 
    FROM students WHERE student_id = p_student_id;
    
    p_old_gpa := v_current_gpa;
    
    -- Calculate average from graded enrollments (R7)
    v_calculated_avg := fn_student_average(p_student_id);
    
    -- If no graded courses, return current GPA unchanged
    IF v_calculated_avg IS NULL THEN
        p_new_gpa := v_current_gpa;
        RETURN;
    END IF;
    
    -- Apply R7 formula: avg_score / 25, capped at 4.00
    p_new_gpa := LEAST(ROUND(v_calculated_avg / 25, 2), 4.00);
    
    -- Only update if GPA actually changed
    IF p_new_gpa != v_current_gpa THEN
        UPDATE students 
        SET gpa = p_new_gpa 
        WHERE student_id = p_student_id;
        
        -- Log GPA update (R8)
        pr_log_action('GPA_UPDATE', p_student_id, NULL, 
            'GPA changed from ' || v_current_gpa || ' to ' || p_new_gpa);
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
    WHEN OTHERS THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
END pr_recalculate_gpa;
/

-- ===========================================
-- VERIFICATION TEST BLOCK
-- Tests all procedures without committing (Rule R9 compliance)
-- ===========================================
DECLARE
    v_msg VARCHAR2(200);
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
    v_test_score NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== Testing Core Procedures ===');
    
    -- Test pr_enroll_student (valid enrollment)
    pr_enroll_student(1001, 101, v_msg);
    DBMS_OUTPUT.PUT_LINE('T1 - Enroll 1001 in 101: ' || v_msg);
    
    -- Test pr_enroll_student (already enrolled)
    pr_enroll_student(1001, 101, v_msg);
    DBMS_OUTPUT.PUT_LINE('T2 - Enroll 1001 in 101 again: ' || v_msg);
    
    -- Test pr_record_score (valid score)
    pr_record_score(1, 87.3, v_msg);
    DBMS_OUTPUT.PUT_LINE('T3 - Record score 87.3: ' || v_msg);
    
    -- Test pr_record_score (invalid score)
    pr_record_score(1, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('T4 - Record score 105: ' || v_msg);
    
    -- Test pr_round_score standalone
    v_test_score := 87.3;
    pr_round_score(v_test_score);
    DBMS_OUTPUT.PUT_LINE('T5 - Round 87.3: ' || v_test_score);
    
    -- Test pr_recalculate_gpa
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('T6 - GPA recalc 1001: ' || v_old_gpa || ' -> ' || v_new_gpa);
    
    -- Rollback all test changes (Rule R9 compliance)
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('All test changes rolled back successfully.');
END;
/