-- =========================================================================
-- SCRIPT: 03_procedures.sql
-- Phase 2: Core Procedures
-- Author: NIYONKURU Patrick | ID: 20251SEN018
-- =========================================================================

-- =========================================================================
-- PROCEDURE: pr_log_action
-- Purpose  : Inserts an action record into REGISTRAR_LOG (Rule R8)
-- Params   : p_action, p_student_id, p_course_id, p_details
-- Rules    : R8
-- =========================================================================
CREATE OR REPLACE PROCEDURE pr_log_action (p_action IN VARCHAR2,p_student_id IN NUMBER,p_course_id  IN NUMBER DEFAULT NULL,p_details    IN VARCHAR2 DEFAULT NULL) IS
BEGIN
INSERT INTO registrar_log (log_id, action, student_id, course_id, details) VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details);
END;
/
-- =========================================================================
-- PROCEDURE: pr_round_score
-- Purpose  : Rounds score to the nearest 0.5 (Rule R5)
-- Params   : p_score IN OUT NUMBER
-- Rules    : R5
-- =========================================================================
CREATE OR REPLACE PROCEDURE pr_round_score (p_score IN OUT NUMBER) IS
BEGIN
IF p_score IS NOT NULL THEN
p_score := ROUND(p_score * 2) / 2;
END IF;
END;
/
-- =========================================================================
-- PROCEDURE: pr_enroll_student
-- Purpose  : Enrolls a student if eligible; logs ENROLL or ENROLL_REJECTED
-- Params   : p_student_id IN, p_course_id IN, p_message OUT
-- =========================================================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (p_student_id IN  students.student_id%TYPE,p_course_id  IN  courses.course_id%TYPE,p_message    OUT VARCHAR2
) IS
v_check VARCHAR2(100);
v_student_name VARCHAR2(100);
v_course_code  VARCHAR2(20);
BEGIN v_check := fn_can_enroll(p_student_id, p_course_id);
IF v_check = 'OK' THEN
-- Get student name and course code for message
v_student_name := fn_student_name(p_student_id);
SELECT course_code INTO v_course_code FROM courses WHERE course_id = p_course_id;
INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status) VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE, 'Active');
pr_log_action('ENROLL', p_student_id, p_course_id, 'Enrolled successfully');
p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code;
ELSE
pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_check);
p_message := 'Rejected: ' || v_check;
END IF;
END ;
/
-- =========================================================================
-- PROCEDURE: pr_record_score
-- Purpose  : Records and rounds score, updates grade, checks existence
-- Params   : p_enrollment_id IN, p_score IN, p_message OUT
-- Rules    : R5, R6
-- =========================================================================
CREATE OR REPLACE PROCEDURE pr_record_score (p_enrollment_id IN enrollments.enrollment_id%TYPE,p_score IN NUMBER,p_message OUT VARCHAR2) IS
v_rounded_score NUMBER := p_score;
v_grade  VARCHAR2(2);
v_student_id students.student_id%TYPE;
v_course_id courses.course_id%TYPE;
v_old_score NUMBER;
BEGIN
-- Validate score range (0 to 100)
IF p_score < 0 OR p_score > 100 THEN
-- Get student and course for logging if enrollment exists
BEGIN
SELECT student_id, course_id, score INTO v_student_id, v_course_id, v_old_score FROM enrollments WHERE enrollment_id = p_enrollment_id;
pr_log_action('SCORE_REJECTED', v_student_id, v_course_id, 'Score ' || p_score || ' out of range (0-100)');
EXCEPTION
WHEN NO_DATA_FOUND THEN
NULL;
END;
p_message := 'Rejected, score unchanged';
RETURN;
END IF;
-- Round score
pr_round_score(v_rounded_score);
v_grade := fn_letter_grade(v_rounded_score);
-- Update enrollment and check if enrollment exists using SQL%ROWCOUNT
UPDATE enrollments SET score = v_rounded_score,grade = v_grade WHERE enrollment_id = p_enrollment_id RETURNING student_id, course_id, score INTO v_student_id, v_course_id, v_old_score;
IF SQL%ROWCOUNT = 0 THEN
p_message := 'Rejected, enrollment not found';
RETURN;
END IF;
pr_log_action('SCORE', v_student_id, v_course_id, 'Score updated from ' || NVL(TO_CHAR(v_old_score), 'NULL') || ' to ' || v_rounded_score);
p_message := 'Score saved: ' || v_rounded_score || ' (' || v_grade || ')';
END ;
/
-- =========================================================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose  : Recalculates student GPA following Rule R7
-- Params   : p_student_id IN, p_old_gpa OUT, p_new_gpa OUT
-- Rules    : R7
-- =========================================================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (p_student_id IN  students.student_id%TYPE,p_old_gpa OUT students.gpa%TYPE,p_new_gpa    OUT students.gpa%TYPE) IS
v_avg_score  NUMBER;
v_graded_cnt NUMBER;
v_old_gpa    students.gpa%TYPE;
v_new_gpa    students.gpa%TYPE;
BEGIN
    -- Get current GPA into local variable
    SELECT gpa INTO v_old_gpa 
    FROM students 
    WHERE student_id = p_student_id;

    -- Check if student has graded courses
    SELECT COUNT(*), AVG(score) 
    INTO v_graded_cnt, v_avg_score 
    FROM enrollments 
    WHERE student_id = p_student_id 
      AND score IS NOT NULL;

    IF v_graded_cnt = 0 THEN
        v_new_gpa := v_old_gpa;
        p_old_gpa := v_old_gpa;
        p_new_gpa := v_new_gpa;
        RETURN;
    END IF;

    -- Calculate new GPA: average / 25, rounded to 2 decimals, max 4.00
    v_new_gpa := ROUND(LEAST(v_avg_score / 25, 4.00), 2);

    IF NVL(v_old_gpa, -1) <> v_new_gpa THEN
        UPDATE students 
        SET gpa = v_new_gpa 
        WHERE student_id = p_student_id;

        pr_log_action('GPA_UPDATE', p_student_id, NULL, 'GPA changed from ' || v_old_gpa || ' to ' || v_new_gpa);
    END IF;

    -- Assign final values to OUT parameters
    p_old_gpa := v_old_gpa;
    p_new_gpa := v_new_gpa;
END;
/