
-- ==============================================================================
-- 03_procedures.sql
-- Phase 2: Core Procedures
-- ==============================================================================

-- ==============================================================================
-- PROCEDURE: pr_log_action
-- Purpose: Records registrar activities into the log table
-- Params : p_action IN, p_student_id IN, p_course_id IN, p_details IN
-- Rules  : R8
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================

CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN VARCHAR2,
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER DEFAULT NULL,
    p_details    IN VARCHAR2 DEFAULT NULL
) IS
BEGIN
    INSERT INTO REGISTRAR_LOG (
        log_id, action, student_id, course_id, details
    ) VALUES (
        REGISTRAR_LOG_SEQ.NEXTVAL, p_action, p_student_id, p_course_id, p_details
    );
END pr_log_action;
/

-- ==============================================================================
-- PROCEDURE: pr_round_score
-- Purpose: Rounds a score to the nearest 0.5
-- Params : p_score IN OUT NUMBER
-- Rules  : R5
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================

CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
) IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END;
/

-- for Testing Block we can use 

SET SERVEROUTPUT ON;
DECLARE
    v_test_score NUMBER := 87.3;
BEGIN
    pr_round_score(v_test_score);
    DBMS_OUTPUT.PUT_LINE('Test 87.3 rounded to: ' || v_test_score);
END;
/

-- The OutPut will be : Test 87.3 rounded to: 87.5

-- ==============================================================================
-- PROCEDURE: pr_enroll_student
-- Purpose: Enrolls a student in a course if rules allow
-- Params : p_student_id IN, p_course_id IN, p_message OUT
-- Rules  : R1, R2, R3, R4, R8
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE,
    p_message    OUT VARCHAR2
) IS
    v_enroll_check VARCHAR2(50);
    v_student_name VARCHAR2(150);
    v_course_code  courses.course_code%TYPE;
BEGIN
   
    v_enroll_check := fn_can_enroll(p_student_id, p_course_id);
    
    IF v_enroll_check = 'OK' THEN
        
        INSERT INTO enrollments (
            enrollment_id, student_id, course_id, enrollment_date, status, score, grade
        ) VALUES (
            enrollment_seq.NEXTVAL, p_student_id, p_course_id, TRUNC(SYSDATE), 'Active', NULL, NULL
        );
        
      
        v_student_name := fn_student_name(p_student_id);
        SELECT course_code INTO v_course_code FROM courses WHERE course_id = p_course_id;
        
        pr_log_action('ENROLL', p_student_id, p_course_id, NULL);
        p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code;
    ELSE
        
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_enroll_check);
        p_message := 'Rejected: ' || v_enroll_check;
    END IF;
END;
/

-- ==============================================================================
-- PROCEDURE: pr_record_score
-- Purpose: Updates an enrollment with a rounded score and letter grade
-- Params : p_enrollment_id IN, p_score IN, p_message OUT
-- Rules  : R5, R6, R8
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================

CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
) IS
    v_rounded_score NUMBER := p_score;
    v_letter_grade  VARCHAR2(1);
    v_student_id    students.student_id%TYPE;
    v_course_id     courses.course_id%TYPE;
    v_old_score     NUMBER;
BEGIN
    IF p_score < 0 OR p_score > 100 THEN
        p_message := 'Rejected, score unchanged';
        
        BEGIN
            SELECT student_id, course_id INTO v_student_id, v_course_id 
            FROM enrollments WHERE enrollment_id = p_enrollment_id;
            pr_log_action('SCORE_REJECTED', v_student_id, v_course_id, 'Score ' || p_score || ' out of range');
        EXCEPTION
            WHEN NO_DATA_FOUND THEN NULL;
        END;
        RETURN;
    END IF;
    BEGIN
        SELECT student_id, course_id, score INTO v_student_id, v_course_id, v_old_score
        FROM enrollments WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            NULL; 
    END;

        pr_round_score(v_rounded_score);
    v_letter_grade := fn_letter_grade(v_rounded_score);

    
    UPDATE enrollments
    SET score = v_rounded_score,
        grade = v_letter_grade
    WHERE enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 0 THEN
        p_message := 'Rejected, enrollment not found';
    ELSE
        pr_log_action('SCORE', v_student_id, v_course_id, 'Old: ' || NVL(TO_CHAR(v_old_score), 'NULL') || ', New: ' || v_rounded_score);
        p_message := 'Score saved: ' || v_rounded_score || ' (' || v_letter_grade || ')';
    END IF;
END;
/

-- ==============================================================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose: Updates student GPA based on graded enrollments
-- Params : p_student_id IN, p_old_gpa OUT, p_new_gpa OUT
-- Rules  : R7, R8
-- Author : SEBATWARE Bonny  ID: 28321
-- ==============================================================================

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN students.student_id%TYPE,
    p_old_gpa    OUT NUMBER,
    p_new_gpa    OUT NUMBER
) IS
    v_average_score NUMBER;
    v_calculated_gpa NUMBER;
BEGIN
    SELECT gpa INTO p_old_gpa 
    FROM students 
    WHERE student_id = p_student_id;

    v_average_score := fn_student_average(p_student_id);

    IF v_average_score IS NULL THEN
        p_new_gpa := p_old_gpa;
        RETURN;
    END IF;

    v_calculated_gpa := LEAST(ROUND(v_average_score / 25, 2), 4.00);
    p_new_gpa := v_calculated_gpa;

    IF NVL(p_old_gpa, -1) != v_calculated_gpa THEN
        UPDATE students 
        SET gpa = v_calculated_gpa 
        WHERE student_id = p_student_id;
        
        pr_log_action('GPA_UPDATE', p_student_id, NULL, 'Old: ' || NVL(TO_CHAR(p_old_gpa), 'NULL') || ', New: ' || v_calculated_gpa);
    END IF;
END;
/
