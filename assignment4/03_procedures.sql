phase2:
-- =========================================== 
-- 1.Procedure: pr_log_action
-- Purpose : Insert a record into REGISTRAR_LOG
-- Params  : p_score IN NUMBER 
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules: R6 
-- Author  : Byiringiro Fredy | ID: 20251IMA024 
-- =========================================== 
CREATE OR REPLACE PROCEDURE pr_log_action (
p_action     IN registrar_log.action%TYPE,
p_student_id IN registrar_log.student_id%TYPE,
p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
p_details    IN registrar_log.details%TYPE DEFAULT NULL)IS
BEGIN
INSERT INTO registrar_log (
log_id,action,student_id,course_id,details)
VALUES (registrar_log_seq.NEXTVAL,p_action,
p_student_id,p_course_id,p_details);
END;
/

-- 2. Procedure: pr_round_scor
-- Purpose : Round a score to the nearest 0.5 using IN OUT parameter

CREATE OR REPLACE PROCEDURE pr_round_score ( p_score IN OUT NUMBER
)IS
BEGIN
p_score := ROUND(p_score * 2) / 2;
END;
/

DECLARE
v_score NUMBER := 87.3;
BEGIN
pr_round_score(v_score);
DBMS_OUTPUT.PUT_LINE('Rounded score: ' || v_score);
END;
/

-- 3. Procedure: pr_enroll_student
-- Purpose : Enroll a student only when fn_can_enroll returns OK

CREATE OR REPLACE PROCEDURE pr_enroll_student (p_student_id IN students.student_id%TYPE,
p_course_id  IN courses.course_id%TYPE,p_message    OUT VARCHAR2)IS
v_result     VARCHAR2(100);
v_course_code courses.course_code%TYPE;
BEGIN
-- enrollment rules
v_result := fn_can_enroll(p_student_id,p_course_id);
IF v_result = 'OK' THEN
SELECT course_code INTO v_course_code
FROM courses WHERE course_id = p_course_id;
-- Insert
INSERT INTO enrollments (
enrollment_id,student_id,course_id, enrollment_date,status,grade,score)
VALUES (enrollment_seq.NEXTVAL,p_student_id,p_course_id,SYSDATE,'Active',
NULL,NULL);
-- Log done enrollment
pr_log_action('ENROLL',p_student_id,p_course_id,
'Enrollment successful);
p_message := 'Enrolled: '|| fn_student_name(p_student_id) || ' in ' || v_course_code;

ELSE

-- Log rejected enrollment
 
pr_log_action('ENROLL_REJECTED',p_student_id,p_course_id,v_result);
p_message := 'Rejected: ' || v_result;

END IF;
END;
/

DECLARE
v_message VARCHAR2(4000);
BEGIN
pr_enroll_student(
1010,103,v_message);
DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

-- 4. Procedure: pr_record_score
-- Purpose : Validate a score, round it,
 update the enrollment's score and letter grade, and log the result.

CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score IN NUMBER,
    p_message OUT VARCHAR2)IS
    v_student_id enrollments.student_id%TYPE;
    v_course_id enrollments.course_id%TYPE;
    v_old_score enrollments.score%TYPE;
    v_new_score NUMBER;
    v_grade enrollments.grade%TYPE;
    v_rows NUMBER;
BEGIN
-- Find the enrollment and old score
BEGIN
SELECT student_id, course_id, score INTO v_student_id, v_course_id, v_old_score
FROM enrollments WHERE enrollment_id = p_enrollment_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN
pr_log_action('SCORE_REJECTED',NULL,NULL,'Enrollment not found: ' || p_enrollment_id);
p_message := 'Rejected: enrollment not found';
RETURN;
END;

 -- Reject scores outside the permitted range
IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
pr_log_action('SCORE_REJECTED',v_student_id,v_course_id,'Invalid score: ' || NVL(TO_CHAR(p_score), 'NULL'));
p_message := 'Rejected: score must be between 0 and 100';
RETURN;
END IF;

-- Round the score to the neare 0.5
 v_new_score := p_score;
pr_round_score(v_new_score);

-- Calculate the letter grade
v_grade := fn_letter_grade(v_new_score);

-- Update the enroll
UPDATE enrollments
SET score = v_new_score,
grade = v_grade
WHERE enrollment_id = p_enrollment_id;

-- Check whether an enroll was updated
v_rows := SQL%ROWCOUNT;

IF v_rows = 0 THEN
pr_log_action('SCORE_REJECTED',v_student_id,v_course_id,
'Enrollment not found: ' || p_enrollment_id);
p_message := 'Rejected: enrollment not found';
RETURN;
END IF;

 -- Log the old and new scores
pr_log_action('SCORE',v_student_id,v_course_id,
'Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL')|| ', new score: ' || TO_CHAR(v_new_score));
p_message := 'Score saved: '
|| TO_CHAR(v_new_score)|| ' (' || v_grade || ')';
END;
/

DECLARE
v_message VARCHAR2(4000);
BEGIN
pr_record_score(3, 91.2, v_message);
DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

-- 5. Procedure: pr_recalculate_gpa
-- Purpose : Recalculate a student's GPA using Rule R7 
and the Phase 1 function fn_student_average.

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
p_student_id IN students.student_id%TYPE,
p_old_gpa    OUT NUMBER,
p_new_gpa    OUT NUMBER
)
IS
v_average NUMBER;
BEGIN
-- Get the current GPA
SELECT gpa
INTO p_old_gpa
FROM students
WHERE student_id = p_student_id;

-- Calculate  average of graded scores
v_average := fn_student_average(p_student_id);

-- Do nothing when no courses have grades
IF v_average IS NULL THEN
 p_new_gpa := p_old_gpa;
 RETURN;
END IF;

-- Calculate th new GPA
p_new_gpa := LEAST(
ROUND(v_average / 25, 2),4.00);

-- Update and log only if the GPA change
IF NVL(p_old_gpa, -1) <> NVL(p_new_gpa, -1) THEN
UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;
pr_log_action('GPA_UPDATE',p_student_id,NULL,
'Old GPA: ' || NVL(TO_CHAR(p_old_gpa), 'NULL')
|| ', new GPA: ' || TO_CHAR(p_new_gpa));
END IF;
END;
/

DECLARE
 v_old_gpa NUMBER;
v_new_gpa NUMBER;
BEGIN
pr_recalculate_gpa(1001,v_old_gpa,v_new_gpa);
DBMS_OUTPUT.PUT_LINE('Old GPA: ' || v_old_gpa);
DBMS_OUTPUT.PUT_LINE('New GPA: ' || v_new_gpa);
END;
/


-- 6.Compile and verify all procedures identified up.

SELECT object_name, status
FROM user_objects
WHERE object_type = 'PROCEDURE'
AND object_name IN ('PR_LOG_ACTION','PR_ROUND_SCORE','PR_ENROLL_STUDENT',
'PR_RECORD_SCORE','PR_RECALCULATE_GPA')ORDER BY object_name;
