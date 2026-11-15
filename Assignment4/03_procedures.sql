--------------------------------------------------------------------------------
-- SCRIPT: 03_procedures.sql
-- PURPOSE: Creating core procedures (pr_log_action, pr_round_score, pr_enroll_student,pr_record_score, pr_recalculate_gpa).
-- AUTHOR: Jean D'Amour Ndagijimana (ID: 20251SEN017)
--------------------------------------------------------------------------------

SET SERVEROUTPUT ON;

-- =============================================================================
-- PROCEDURE: pr_log_action
-- Purpose: Inserts a row into REGISTRAR_LOG using sequence.
-- Rules  : R8 (No COMMIT or ROLLBACK)
-- =============================================================================
CREATE OR REPLACE PROCEDURE pr_log_action (p_action IN VARCHAR2,p_student_id IN NUMBER,p_course_id IN NUMBER DEFAULT NULL,p_details IN VARCHAR2 DEFAULT NULL) IS
BEGIN
INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details);
END;
/

-- =============================================================================
-- PROCEDURE: pr_round_score
-- Purpose: Rounds score to nearest 0.5 in-place.
-- Rules  : R5
-- =============================================================================
CREATE OR REPLACE PROCEDURE pr_round_score (p_score IN OUT NUMBER) IS
BEGIN
IF p_score IS NOT NULL THEN 
p_score := ROUND(p_score * 2) / 2;
END IF;
END;
/

-- =============================================================================
-- PROCEDURE: pr_enroll_student
-- Purpose: Enrolls student if fn_can_enroll returns 'OK', logs actions.
-- =============================================================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (p_student_id IN NUMBER,p_course_id  IN NUMBER,p_message    OUT VARCHAR2) IS
v_check VARCHAR2(100);
v_student_name VARCHAR2(100);
v_course_code courses.course_code%TYPE;
v_new_id NUMBER;
BEGIN

-- 1. Check eligibility first

v_check := fn_can_enroll(p_student_id, p_course_id);

-- 2. Only look up names/codes and insert if everything is OK

IF v_check = 'OK' THEN
v_student_name := fn_student_name(p_student_id);
        
SELECT course_code INTO v_course_code FROM courses WHERE course_id = p_course_id;

SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_new_id FROM enrollments;
        
INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)VALUES (v_new_id, p_student_id, p_course_id, SYSDATE, 'Active');
pr_log_action('ENROLL', p_student_id, p_course_id, 'Enrolled successfully');
p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code;
ELSE
pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_check);
p_message := 'Rejected: ' || v_check;
END IF;
END pr_enroll_student;
/

-- =============================================================================
-- PROCEDURE: pr_record_score
-- Purpose: Records score if valid, rounds score, updates score and grade, logs.
-- Rules  : R5, R6
-- =============================================================================
CREATE OR REPLACE PROCEDURE pr_record_score (p_enrollment_id IN NUMBER,p_score IN NUMBER,p_message OUT VARCHAR2) IS
v_rounded_score NUMBER := p_score;
v_student_id NUMBER;
v_course_id NUMBER;
v_old_score NUMBER;
v_grade VARCHAR2(2);
v_rows NUMBER;
BEGIN
IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
BEGIN
SELECT student_id, course_id, score INTO v_student_id, v_course_id, v_old_score
FROM enrollments WHERE enrollment_id = p_enrollment_id;
pr_log_action('SCORE_REJECTED', v_student_id, v_course_id, 'Score out of range: ' || p_score);
EXCEPTION
WHEN NO_DATA_FOUND THEN
pr_log_action('SCORE_REJECTED', NULL, NULL, 'Enrollment ID not found: ' || p_enrollment_id);
END;
p_message := 'Rejected, score unchanged';
RETURN;
END IF;

pr_round_score(v_rounded_score);
v_grade := fn_letter_grade(v_rounded_score);

BEGIN
SELECT student_id, course_id, score 
INTO v_student_id, v_course_id, v_old_score
FROM enrollments 
WHERE enrollment_id = p_enrollment_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN
pr_log_action('SCORE_REJECTED', NULL, NULL, 'Enrollment ID not found: ' || p_enrollment_id);
p_message := 'Rejected, enrollment not found';
RETURN;
END;

UPDATE enrollments
SET score = v_rounded_score,
grade = v_grade
WHERE enrollment_id = p_enrollment_id;

v_rows := SQL%ROWCOUNT;

IF v_rows > 0 THEN
pr_log_action('SCORE', v_student_id, v_course_id, 'Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL') || ', New score: ' || v_rounded_score || ' (' || v_grade || ')');
p_message := 'Score saved: ' || v_rounded_score || ' (' || v_grade || ')';
END IF;
END;
/

-- =============================================================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose: Recalculating GPA (R7) using fn_student_average, updates students table, logs.
-- Rules  : R7
-- =============================================================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (p_student_id IN NUMBER,p_old_gpa OUT NUMBER,p_new_gpa OUT NUMBER) IS
v_calc_avg NUMBER;
v_current_gpa NUMBER;
v_graded_count NUMBER;
BEGIN
SELECT gpa INTO v_current_gpa
FROM students
WHERE student_id = p_student_id;

p_old_gpa := v_current_gpa;

SELECT COUNT(*) 
INTO v_graded_count
FROM enrollments
WHERE student_id = p_student_id
AND score IS NOT NULL;

IF v_graded_count = 0 THEN
p_new_gpa := v_current_gpa;
RETURN;
END IF;

v_calc_avg := fn_student_average(p_student_id);
p_new_gpa := ROUND(LEAST(v_calc_avg / 25, 4.00), 2);

IF p_old_gpa <> p_new_gpa THEN
UPDATE students
SET gpa = p_new_gpa
WHERE student_id = p_student_id;

pr_log_action('GPA_UPDATE', p_student_id, NULL, 'Old GPA: ' || p_old_gpa || ', New GPA: ' || p_new_gpa);
END IF;
EXCEPTION
WHEN NO_DATA_FOUND THEN
p_old_gpa := NULL;
p_new_gpa := NULL;
END;
/