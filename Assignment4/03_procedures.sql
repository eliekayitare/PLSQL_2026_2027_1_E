SET SERVEROUTPUT ON;

-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : writes one row to REGISTRAR_LOG (every other procedure uses it for logging)
-- Params  : p_action     IN registrar_log.action%TYPE
--           p_student_id IN registrar_log.student_id%TYPE
--           p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL
--           p_details    IN registrar_log.details%TYPE   DEFAULT NULL
-- Rules   : R8, R9 (no COMMIT / ROLLBACK)
-- Author  : Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_log_action (
p_action     IN registrar_log.action%TYPE,
p_student_id IN registrar_log.student_id%TYPE,
p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
p_details    IN registrar_log.details%TYPE   DEFAULT NULL
)
IS
BEGIN

INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details);
END pr_log_action;
/

BEGIN
pr_log_action('ENROLL', 1001, 101, 'manual test row');
pr_log_action('GPA_UPDATE', 1001);
END;
/


-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : rounds a score to the nearest 0.5 and hands it back in the same parameter
-- Params  : p_score IN OUT enrollments.score%TYPE
-- Rules   : R5, R9
-- Author  : Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_round_score (
p_score IN OUT enrollments.score%TYPE
)
IS
BEGIN
p_score := ROUND(p_score * 2) / 2;
END pr_round_score;
/

DECLARE
v_score NUMBER := 87.3;
BEGIN
DBMS_OUTPUT.PUT_LINE('Before: ' || v_score);
pr_round_score(v_score);
DBMS_OUTPUT.PUT_LINE('After : ' || v_score);
END;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : enrolls a student if fn_can_enroll says 'OK'; otherwise inserts nothing and logs the reason
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_course_id  IN  courses.course_id%TYPE
--           p_message    OUT VARCHAR2
-- Rules   : R1, R2, R3, R4 (through fn_can_enroll), R8, R9
-- Author  : Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_enroll_student (
p_student_id IN  students.student_id%TYPE,
p_course_id  IN  courses.course_id%TYPE,
p_message    OUT VARCHAR2
)
IS
v_check VARCHAR2(50);               
v_code  courses.course_code%TYPE;  
BEGIN
v_check := fn_can_enroll(p_student_id, p_course_id);
IF v_check = 'OK' THEN
SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;

INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status, grade, score)
VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE, 'Active', NULL, NULL);

pr_log_action('ENROLL', p_student_id, p_course_id, 'Enrolled in ' || v_code);
p_message := 'Enrolled: ' || fn_student_name(p_student_id) || ' in ' || v_code;
   ELSE

 pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_check);
 p_message := 'Rejected: ' || v_check;
 END IF;
EXCEPTION

WHEN DUP_VAL_ON_INDEX THEN
pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, 'ALREADY ENROLLED');
p_message := 'Rejected: ALREADY ENROLLED';
END pr_enroll_student;
/

DECLARE
v_msg VARCHAR2(200);
BEGIN
pr_enroll_student(1010, 103, v_msg);   DBMS_OUTPUT.PUT_LINE(v_msg);
pr_enroll_student(1001, 101, v_msg);   DBMS_OUTPUT.PUT_LINE(v_msg);
pr_enroll_student(9999, 101, v_msg);   DBMS_OUTPUT.PUT_LINE(v_msg);
END;
/


-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : validates, rounds and stores a score and its letter grade, and logs the result
-- Params  : p_enrollment_id IN  enrollments.enrollment_id%TYPE
--           p_score         IN  enrollments.score%TYPE
--           p_message       OUT VARCHAR2
-- Rules   : R5, R6, R8, R9
-- Author  : Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_record_score (
p_enrollment_id IN  enrollments.enrollment_id%TYPE,
p_score IN  enrollments.score%TYPE,
p_message  OUT VARCHAR2
)
IS
v_score enrollments.score%TYPE;  
v_old_score  enrollments.score%TYPE;
v_student_id enrollments.student_id%TYPE;
v_course_id  enrollments.course_id%TYPE;
v_grade enrollments.grade%TYPE;
v_rows NUMBER;
BEGIN

SELECT MAX(score), MAX(student_id), MAX(course_id)
INTO v_old_score, v_student_id, v_course_id
FROM enrollments
WHERE enrollment_id = p_enrollment_id;

IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
'Enrollment ' || p_enrollment_id || ': score ' || NVL(TO_CHAR(p_score), 'NULL') || ' outside 0-100');
p_message := 'Rejected: score must be between 0 and 100';
RETURN;
END IF;


v_score := p_score;
pr_round_score(v_score);
v_grade := fn_letter_grade(v_score);

UPDATE enrollments
SET score = v_score,
grade = v_grade
WHERE  enrollment_id = p_enrollment_id;


 v_rows := SQL%ROWCOUNT;

IF v_rows = 0 THEN
pr_log_action('SCORE_REJECTED', NULL, NULL, 'Enrollment ' || p_enrollment_id || ' not found');
p_message := 'Rejected: enrollment not found';
ELSE
pr_log_action('SCORE', v_student_id, v_course_id,
'Enrollment ' || p_enrollment_id || ': score ' || NVL(TO_CHAR(v_old_score), 'NULL') || ' -> ' || v_score);
 p_message := 'Score saved: ' || RTRIM(TO_CHAR(v_score, 'FM990.9'), '.') || ' (' || v_grade || ')';
    END IF;
END pr_record_score;
/


DECLARE
v_msg VARCHAR2(200);
BEGIN
pr_record_score(3,     91.2, v_msg);   DBMS_OUTPUT.PUT_LINE(v_msg);
pr_record_score(5,    105,   v_msg);   DBMS_OUTPUT.PUT_LINE(v_msg);
pr_record_score(9999,  80,   v_msg);   DBMS_OUTPUT.PUT_LINE(v_msg);
END;
/


-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : recalculates a student's GPA from graded scores and logs a change
-- Params  : p_student_id IN  students.student_id%TYPE
--           p_old_gpa    OUT students.gpa%TYPE
--           p_new_gpa    OUT students.gpa%TYPE
-- Rules   : R7, R8, R9
-- Author  : Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
p_student_id IN  students.student_id%TYPE,
p_old_gpa    OUT students.gpa%TYPE,
p_new_gpa    OUT students.gpa%TYPE
)
IS
v_avg  NUMBER;
v_calc students.gpa%TYPE;
BEGIN
SELECT gpa INTO p_old_gpa FROM students WHERE student_id = p_student_id;

v_avg := fn_student_average(p_student_id);

IF v_avg IS NULL THEN
p_new_gpa := p_old_gpa;
RETURN;
 END IF;


 v_calc := LEAST(ROUND(v_avg / 25, 2), 4);

IF p_old_gpa IS NULL OR v_calc <> p_old_gpa THEN
UPDATE students SET gpa = v_calc WHERE student_id = p_student_id;
pr_log_action('GPA_UPDATE', p_student_id, NULL,
'GPA ' || TO_CHAR(p_old_gpa, 'FM0.00') || ' -> ' || TO_CHAR(v_calc, 'FM0.00'));
END IF;

p_new_gpa := v_calc;   -- equals the old GPA when nothing changed
EXCEPTION
WHEN NO_DATA_FOUND THEN
p_old_gpa := NULL;
p_new_gpa := NULL;
END pr_recalculate_gpa;
/


DECLARE
v_old students.gpa%TYPE;
v_new students.gpa%TYPE;
BEGIN
pr_recalculate_gpa(1001, v_old, v_new);
DBMS_OUTPUT.PUT_LINE('GPA of 1001: ' || v_old || ' -> ' || v_new);
pr_recalculate_gpa(9999, v_old, v_new);
DBMS_OUTPUT.PUT_LINE('GPA of 9999: ' || NVL(TO_CHAR(v_old), 'NULL') || ' -> ' || NVL(TO_CHAR(v_new), 'NULL'));
END;
/
