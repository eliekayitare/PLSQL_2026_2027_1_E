SET SERVEROUTPUT ON;

-- ===========================================
-- PHASE 2: Core Procedures
-- Author : RWANGABWOBA IGIRANEZA MARIE PAUL | ID: 28210
-- ===========================================

-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : Inserts a row into the REGISTRAR_LOG table
-- Params : p_action IN, p_student_id IN, p_course_id IN (Default NULL), p_details IN (Default NULL)
-- Rules : R8
-- Author : RWANGABWOBA IGIRANEZA MARIE PAUL | ID: 28210
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action IN VARCHAR2, 
    p_student_id IN NUMBER, 
    p_course_id IN NUMBER DEFAULT NULL, 
    p_details IN VARCHAR2 DEFAULT NULL
) IS
BEGIN
    INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details);
END;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : Rounds a score to the nearest 0.5
-- Params : p_score IN OUT NUMBER
-- Rules : R5
-- Author : RWANGABWOBA IGIRANEZA MARIE PAUL | ID: 28210
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score (p_score IN OUT NUMBER) IS
BEGIN
    IF p_score IS NOT NULL THEN
        p_score := ROUND(p_score * 2) / 2;
    END IF;
END;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : Checks rules and enrolls a student
-- Params : p_student_id IN, p_course_id IN, p_message OUT
-- Rules : R1, R2, R3, R4, R8
-- Author : RWANGABWOBA IGIRANEZA MARIE PAUL | ID: 28210
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN NUMBER, 
    p_course_id IN NUMBER, 
    p_message OUT VARCHAR2
) IS
    v_check VARCHAR2(50);
    v_student_name VARCHAR2(100);
    v_course_code courses.course_code%TYPE;
BEGIN
    v_check := fn_can_enroll(p_student_id, p_course_id);
    
    IF v_check = 'OK' THEN
        INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
        VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE, 'Active');
        
        v_student_name := fn_student_name(p_student_id);
        SELECT course_code INTO v_course_code FROM courses WHERE course_id = p_course_id;
        
        pr_log_action('ENROLL', p_student_id, p_course_id, 'Student ' || v_student_name || ' enrolled in ' || v_course_code);
        p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code;
    ELSE
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_check);
        p_message := 'Rejected: ' || v_check;
    END IF;
END;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : Records a score and grade for an enrollment
-- Params : p_enrollment_id IN, p_score IN, p_message OUT
-- Rules : R5, R6, R8
-- Author : RWANGABWOBA IGIRANEZA MARIE PAUL | ID: 28210
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN NUMBER, 
    p_score IN NUMBER, 
    p_message OUT VARCHAR2
) IS
    v_old_score enrollments.score%TYPE;
    v_new_score NUMBER;
    v_letter VARCHAR2(2);
BEGIN
    IF p_score < 0 OR p_score > 100 THEN
        pr_log_action('SCORE_REJECTED', NULL, NULL, 'Enrollment ' || p_enrollment_id || ' invalid score: ' || p_score);
        p_message := 'Rejected: score out of bounds';
        RETURN;
    END IF;

    BEGIN
        SELECT score INTO v_old_score FROM enrollments WHERE enrollment_id = p_enrollment_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
        pr_log_action('SCORE_REJECTED', NULL, NULL, 'Enrollment ' || p_enrollment_id || ' not found');
        p_message := 'Rejected: enrollment not found';
        RETURN;
    END;

    v_new_score := p_score;
    pr_round_score(v_new_score);
    
    v_letter := fn_letter_grade(v_new_score);

    UPDATE enrollments 
    SET score = v_new_score, grade = v_letter
    WHERE enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT > 0 THEN
        pr_log_action('SCORE', NULL, NULL, 'Enrollment ' || p_enrollment_id || ' score ' || NVL(TO_CHAR(v_old_score), 'NULL') || ' -> ' || v_new_score);
        p_message := 'Score saved: ' || v_new_score || ' (' || v_letter || ')';
    ELSE
        p_message := 'Rejected: unknown error';
    END IF;
END;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : Recalculates a student's GPA (R7)
-- Params : p_student_id IN, p_old_gpa OUT, p_new_gpa OUT
-- Rules : R7, R8
-- Author : RWANGABWOBA IGIRANEZA MARIE PAUL | ID: 28210
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN NUMBER, 
    p_old_gpa OUT NUMBER, 
    p_new_gpa OUT NUMBER
) IS
    v_avg NUMBER;
    v_calc_gpa NUMBER;
BEGIN
    SELECT gpa INTO p_old_gpa FROM students WHERE student_id = p_student_id;
    
    v_avg := fn_student_average(p_student_id);
    
    IF v_avg IS NULL THEN
        p_new_gpa := p_old_gpa;
    ELSE
        v_calc_gpa := LEAST(ROUND(v_avg / 25, 2), 4.00);
        
        IF v_calc_gpa != p_old_gpa THEN
            UPDATE students SET gpa = v_calc_gpa WHERE student_id = p_student_id;
            pr_log_action('GPA_UPDATE', p_student_id, NULL, 'GPA changed from ' || p_old_gpa || ' to ' || v_calc_gpa);
            p_new_gpa := v_calc_gpa;
        ELSE
            p_new_gpa := p_old_gpa;
        END IF;
    END IF;
END;
/

-- ===========================================
-- PHASE 2 TEST BLOCK
-- ===========================================
DECLARE
    v_score_test NUMBER := 87.3;
    v_msg VARCHAR2(200);
    v_old NUMBER;
    v_new NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Testing pr_round_score ---');
    DBMS_OUTPUT.PUT_LINE('Before rounding: ' || v_score_test);
    pr_round_score(v_score_test);
    DBMS_OUTPUT.PUT_LINE('After rounding: ' || v_score_test); 
    
    DBMS_OUTPUT.PUT_LINE('--- Testing pr_enroll_student ---');
    -- CHANGE 1099 TO A REAL ID IF NEEDED, AND USE A COURSE ID THEY ARE NOT IN
    pr_enroll_student(1099, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
    
    DBMS_OUTPUT.PUT_LINE('--- Testing pr_record_score ---');
    -- We use enrollment_id 3 from the lab data
    pr_record_score(3, 91.2, v_msg);
    DBMS_OUTPUT.PUT_LINE(v_msg);
    
    DBMS_OUTPUT.PUT_LINE('--- Testing pr_recalculate_gpa ---');
    -- CHANGE 1099 TO A REAL ID IF NEEDED
    pr_recalculate_gpa(1099, v_old, v_new);
    DBMS_OUTPUT.PUT_LINE('GPA for 1099: ' || v_old || ' -> ' || v_new);
    
    ROLLBACK;
END;
/