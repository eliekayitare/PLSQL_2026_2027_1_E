-- Query: 03_procedures.sql
-- This Query will : Create core procedures (logging, rounding, enrollment, grading, GPA)
-- 2.1 pr_log_action
CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN VARCHAR2,
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER DEFAULT NULL,
    p_details    IN VARCHAR2 DEFAULT NULL
) IS
BEGIN
    INSERT INTO REGISTRAR_LOG (log_id, action, student_id, course_id, details)
    VALUES (REGISTRAR_LOG_SEQ.NEXTVAL, p_action, p_student_id, p_course_id, p_details);
END pr_log_action;
/
-- 2.2 pr_round_score
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
) IS
BEGIN
    IF p_score IS NOT NULL THEN
        p_score := ROUND(p_score * 2) / 2;
    END IF;
END pr_round_score;
/
-- 2.3 pr_enroll_student
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER,
    p_message    OUT VARCHAR2
) IS
    v_check VARCHAR2(100);
    v_name  VARCHAR2(100);
    v_code  VARCHAR2(20);
BEGIN
    v_check := fn_can_enroll(p_student_id, p_course_id);
    v_name  := fn_student_name(p_student_id);
    SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;
    IF v_check = 'OK' THEN
        INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
        VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE, 'Active');
        
        pr_log_action('ENROLL', p_student_id, p_course_id, 'Enrolled successfully');
        p_message := 'Enrolled: ' || v_name || ' in ' || v_code;
    ELSE
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_check);
        p_message := 'Rejected: ' || v_check;
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        p_message := 'Rejected: ' || SQLERRM;
END pr_enroll_student;
/
-- 2.4 pr_record_score
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN NUMBER,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
) IS
    v_score      NUMBER := p_score;
    v_old_score  NUMBER;
    v_student_id NUMBER;
    v_course_id  NUMBER;
    v_grade      VARCHAR2(2);
BEGIN
    IF v_score < 0 OR v_score > 100 THEN
        SELECT student_id, course_id INTO v_student_id, v_course_id 
        FROM enrollments WHERE enrollment_id = p_enrollment_id;
        
        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id, 'Score out of range: ' || p_score);
        p_message := 'Rejected, score unchanged';
        RETURN;
    END IF;
    
    -- Get old score & IDs
    SELECT student_id, course_id, score 
    INTO v_student_id, v_course_id, v_old_score 
    FROM enrollments 
    WHERE enrollment_id = p_enrollment_id;
    
    -- Round score
    pr_round_score(v_score);
    v_grade := fn_letter_grade(v_score);
    
    UPDATE enrollments
    SET score = v_score, grade = v_grade
    WHERE enrollment_id = p_enrollment_id;
    
    IF SQL%ROWCOUNT = 0 THEN
        p_message := 'Rejected, enrollment not found';
        RETURN;
    END IF;
    
    pr_log_action('SCORE', v_student_id, v_course_id, 'Score changed from ' || NVL(TO_CHAR(v_old_score), 'NONE') || ' to ' || v_score);
    p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_message := 'Rejected, enrollment not found';
END pr_record_score;

/
-- 2.5 pr_recalculate_gpa
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN  NUMBER,
    p_old_gpa    OUT NUMBER,
    p_new_gpa    OUT NUMBER
) IS
    v_avg  NUMBER;
    v_calc NUMBER;
BEGIN
    SELECT gpa INTO p_old_gpa FROM students WHERE student_id = p_student_id;
    
    v_avg := fn_student_average(p_student_id);
    
    IF v_avg IS NULL THEN
        p_new_gpa := p_old_gpa;
        RETURN;
    END IF;
    
    v_calc := ROUND(v_avg / 25, 2);
    IF v_calc > 4.00 THEN
        v_calc := 4.00;
    END IF;
    
    p_new_gpa := v_calc;
    
    IF p_old_gpa <> p_new_gpa THEN
        UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;
        pr_log_action('GPA_UPDATE', p_student_id, NULL, 'GPA changed from ' || p_old_gpa || ' to ' || p_new_gpa);
    END IF;
END pr_recalculate_gpa;
/
