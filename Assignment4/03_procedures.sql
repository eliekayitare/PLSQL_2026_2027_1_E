-- ========================================================
-- SCRIPT : 02_procedures.sql
-- PURPOSE: Create transaction-safe procedures with headers
-- AUTHOR : Shema Cedric | ID: 29545
-- ========================================================

SET SERVEROUTPUT ON;
SET DEFINE OFF;

-- ========================================================
-- PROCEDURE: pr_log_action
-- Purpose : Logs registrar actions to registrar_log table
-- Params  : p_action IN VARCHAR2, p_student_id IN NUMBER DEFAULT NULL, p_course_id IN NUMBER DEFAULT NULL, p_details IN VARCHAR2 DEFAULT NULL
-- Rules   : Logging standard
-- ========================================================
CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action     IN VARCHAR2,
    p_student_id IN NUMBER DEFAULT NULL,
    p_course_id  IN NUMBER DEFAULT NULL,
    p_details    IN VARCHAR2 DEFAULT NULL
) IS
BEGIN
    INSERT INTO registrar_log (
        log_id, action, student_id, course_id, details
    ) VALUES (
        registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details
    );
END pr_log_action;
/

-- ========================================================
-- PROCEDURE: pr_round_score
-- Purpose : Rounds score to the nearest 0.5 increment
-- Params  : p_score IN OUT NUMBER
-- Rules   : R6
-- ========================================================
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
) IS
BEGIN
    IF p_score IS NOT NULL THEN
        p_score := ROUND(p_score * 2) / 2;
    END IF;
END pr_round_score;
/

-- ========================================================
-- PROCEDURE: pr_enroll_student
-- Purpose : Enrolls a student in a course if validation passes, logging the result
-- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER, p_message OUT VARCHAR2
-- Rules   : R1, R2, R3, R4
-- ========================================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER,
    p_message    OUT VARCHAR2
) IS
    v_check        VARCHAR2(100);
    v_student_name VARCHAR2(100);
    v_course_code  courses.course_code%TYPE;
BEGIN
    v_check := fn_can_enroll(p_student_id, p_course_id);
    v_student_name := fn_student_name(p_student_id);

    SELECT course_code INTO v_course_code FROM courses WHERE course_id = p_course_id;

    IF v_check = 'OK' THEN
        INSERT INTO enrollments (
            enrollment_id, student_id, course_id, enrollment_date, status
        ) VALUES (
            enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE, 'Active'
        );

        p_message := 'Enrolled: ' || v_student_name || ' in [' || v_course_code || ']';
        pr_log_action('ENROLL', p_student_id, p_course_id, p_message);
    ELSE
        p_message := 'Rejected: ' || v_check;
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, p_message);
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        p_message := 'Rejected: ' || v_check;
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, SQLERRM);
END pr_enroll_student;
/

-- ========================================================
-- PROCEDURE: pr_record_score
-- Purpose : Records or updates a student score for an enrollment, validating ranges and assigning grades
-- Params  : p_enrollment_id IN NUMBER, p_score IN NUMBER, p_message OUT VARCHAR2
-- Rules   : R5, R6
-- ========================================================
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN NUMBER,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
) IS
    v_old_score     enrollments.score%TYPE;
    v_new_score     NUMBER := p_score;
    v_grade         VARCHAR2(2);
    v_student_id    enrollments.student_id%TYPE;
    v_course_id     enrollments.course_id%TYPE;
BEGIN
    IF p_score < 0 OR p_score > 100 THEN
        BEGIN
            SELECT student_id, course_id INTO v_student_id, v_course_id 
            FROM enrollments WHERE enrollment_id = p_enrollment_id;
        EXCEPTION WHEN NO_DATA_FOUND THEN 
            v_student_id := NULL; v_course_id := NULL;
        END;
        
        p_message := 'Rejected, score unchanged';
        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id, 'Score ' || p_score || ' out of range for enrollment ' || p_enrollment_id);
        RETURN;
    END IF;

    pr_round_score(v_new_score);
    v_grade := fn_letter_grade(v_new_score);

    SELECT score, student_id, course_id 
    INTO v_old_score, v_student_id, v_course_id
    FROM enrollments
    WHERE enrollment_id = p_enrollment_id;

    UPDATE enrollments
    SET score = v_new_score,
        grade = v_grade
    WHERE enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 0 THEN
        p_message := 'Rejected, enrollment not found';
        pr_log_action('SCORE_REJECTED', NULL, NULL, 'Enrollment ID ' || p_enrollment_id || ' not found');
        RETURN;
    END IF;

    p_message := 'Score saved: ' || v_new_score || ' (' || v_grade || ')';
    pr_log_action('SCORE', v_student_id, v_course_id, 'Enrollment ' || p_enrollment_id || ': old score ' || v_old_score || ' -> new score ' || v_new_score);
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_message := 'Rejected, enrollment not found';
        pr_log_action('SCORE_REJECTED', NULL, NULL, 'Enrollment ID ' || p_enrollment_id || ' not found');
    WHEN OTHERS THEN
        p_message := 'Rejected, score unchanged';
        pr_log_action('SCORE_REJECTED', NULL, NULL, SQLERRM);
END pr_record_score;
/

-- ========================================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : Recalculates and updates GPA for a specific student based on graded coursework
-- Params  : p_student_id IN NUMBER, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER
-- Rules   : R7
-- ========================================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN NUMBER,
    p_old_gpa    OUT NUMBER,
    p_new_gpa    OUT NUMBER
) IS
    v_old_val NUMBER;
    v_avg     NUMBER;
BEGIN
    SELECT gpa INTO v_old_val FROM students WHERE student_id = p_student_id;
    p_old_gpa := v_old_val;
    
    v_avg := fn_student_average(p_student_id);

    IF v_avg IS NULL THEN
        p_new_gpa := v_old_val;
        RETURN;
    END IF;

    p_new_gpa := ROUND(v_avg / 25, 2);
    IF p_new_gpa > 4.00 THEN
        p_new_gpa := 4.00;
    END IF;

    IF p_new_gpa != v_old_val THEN
        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;

        pr_log_action('GPA_UPDATE', p_student_id, NULL, 'GPA changed from ' || v_old_val || ' to ' || p_new_gpa);
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
END pr_recalculate_gpa;
/