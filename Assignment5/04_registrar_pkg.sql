--------------------------------------------------------------------------------
-- SCRIPT: 04_registrar_pkg.sql
-- PURPOSE: Phase 3 - Core registrar package specification and body (R1-R9).
-- AUTHOR: Jean D'Amour Ndagijimana | ID: 20251SEN017
--------------------------------------------------------------------------------

SET SERVEROUTPUT ON;

CREATE OR REPLACE PACKAGE registrar_pkg AS
PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_id IN NUMBER, p_message OUT VARCHAR2);
PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_code IN VARCHAR2, p_message OUT VARCHAR2);
PROCEDURE record_score(p_enrollment_id IN NUMBER, p_score IN OUT NUMBER, p_message OUT VARCHAR2);
PROCEDURE recalculate_gpa(p_student_id IN NUMBER, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER);
PROCEDURE print_session_summary;
PROCEDURE reset_session;
END registrar_pkg;
/

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

-- Private package variables for session state tracking
g_enrolled_count   NUMBER := 0;
g_rejected_count   NUMBER := 0;
g_saved_score_cnt  NUMBER := 0;
g_rej_score_cnt    NUMBER := 0;
g_gpa_update_cnt   NUMBER := 0;
g_session_start    TIMESTAMP;
g_current_semester VARCHAR2(50);

-- Forward declaration of private helper procedure
PROCEDURE log_action(p_action IN VARCHAR2,p_student_id IN NUMBER,p_course_id  IN NUMBER DEFAULT NULL,p_details IN VARCHAR2 DEFAULT NULL);

-- Private validation function returning 'OK' or error code
FUNCTION can_enroll(p_student_id IN NUMBER, p_course_id IN NUMBER) RETURN VARCHAR2 IS
v_status students.status%TYPE;
v_gpa    students.gpa%TYPE;
v_ccode  courses.course_code%TYPE;
v_exists NUMBER;
v_seats  NUMBER;
BEGIN
BEGIN
SELECT status, gpa INTO v_status, v_gpa FROM students WHERE student_id = p_student_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN 'STUDENT NOT FOUND';
END;

IF v_status <> reg_constants_pkg.c_status_active THEN
RETURN 'STUDENT NOT ACTIVE';
END IF;

BEGIN
SELECT course_code INTO v_ccode FROM courses WHERE course_id = p_course_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN 'COURSE NOT FOUND';
END;

SELECT COUNT(*) INTO v_exists FROM enrollments WHERE student_id = p_student_id AND course_id = p_course_id;

IF v_exists > 0 THEN
RETURN 'ALREADY ENROLLED';
END IF;

v_seats := reg_util_pkg.seats_left(p_course_id);
IF v_seats IS NOT NULL AND v_seats <= 0 THEN
RETURN 'COURSE FULL';
END IF;

IF REGEXP_SUBSTR(v_ccode, '[0-9]') = '5' AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 THEN
RETURN 'GPA TOO LOW';
END IF;

RETURN 'OK';
END can_enroll;

PROCEDURE log_action(p_action IN VARCHAR2,p_student_id IN NUMBER,p_course_id  IN NUMBER DEFAULT NULL,p_details    IN VARCHAR2 DEFAULT NULL) IS
BEGIN
INSERT INTO registrar_log (log_id, action, student_id, course_id, details) VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details);
END log_action;

-- Public enrollment version 1 (by course ID)
PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_id IN NUMBER, p_message OUT VARCHAR2) IS
v_check VARCHAR2(100);
v_name VARCHAR2(100);
v_code courses.course_code%TYPE;
v_new_id NUMBER;
BEGIN
v_check := can_enroll(p_student_id, p_course_id);

IF v_check = 'OK' THEN
v_name := reg_util_pkg.student_name(p_student_id);
SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;
SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_new_id FROM enrollments;

INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
VALUES (v_new_id, p_student_id, p_course_id, SYSDATE, reg_constants_pkg.c_status_active);

log_action(reg_constants_pkg.c_action_enroll, p_student_id, p_course_id, 'Enrolled successfully');
g_enrolled_count := g_enrolled_count + 1;
p_message := 'Enrolled: ' || v_name || ' in ' || v_code || ' (' || g_current_semester || ')';
ELSE
log_action(reg_constants_pkg.c_action_enroll_rejected, p_student_id, p_course_id, v_check);
g_rejected_count := g_rejected_count + 1;
p_message := 'Rejected: ' || v_check;
END IF;
END enroll_student;

-- Public enrollment version 2 (by course code) - delegates to version 1
PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_code IN VARCHAR2, p_message OUT VARCHAR2) IS
v_course_id courses.course_id%TYPE;
BEGIN
BEGIN
SELECT course_id INTO v_course_id FROM courses WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));
EXCEPTION
WHEN NO_DATA_FOUND THEN
g_rejected_count := g_rejected_count + 1;
log_action(reg_constants_pkg.c_action_enroll_rejected, p_student_id, NULL, 'COURSE NOT FOUND');
p_message := 'Rejected: COURSE NOT FOUND';
RETURN;
END;
enroll_student(p_student_id, v_course_id, p_message);
END enroll_student;

PROCEDURE record_score(p_enrollment_id IN NUMBER, p_score IN OUT NUMBER, p_message OUT VARCHAR2) IS
v_student_id NUMBER;
v_course_id NUMBER;
v_old_score NUMBER;
v_grade VARCHAR2(2);
BEGIN
IF p_score IS NULL OR p_score < reg_constants_pkg.c_score_min OR p_score > reg_constants_pkg.c_score_max THEN
BEGIN
SELECT student_id, course_id INTO v_student_id, v_course_id FROM enrollments WHERE enrollment_id = p_enrollment_id;
log_action(reg_constants_pkg.c_action_score_rejected, v_student_id, v_course_id, 'Score out of range: ' || p_score);
EXCEPTION
WHEN NO_DATA_FOUND THEN
log_action(reg_constants_pkg.c_action_score_rejected, NULL, NULL, 'Enrollment ID not found: ' || p_enrollment_id);
END;
g_rej_score_cnt := g_rej_score_cnt + 1;
p_message := 'Rejected, score unchanged';
RETURN;
END IF;

p_score := reg_util_pkg.round_score(p_score);
v_grade := reg_util_pkg.letter_grade(p_score);

BEGIN
SELECT student_id, course_id, score INTO v_student_id, v_course_id, v_old_score FROM enrollments WHERE enrollment_id = p_enrollment_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN
g_rej_score_cnt := g_rej_score_cnt + 1;
log_action(reg_constants_pkg.c_action_score_rejected, NULL, NULL, 'Enrollment ID not found: ' || p_enrollment_id);
p_message := 'Rejected, enrollment not found';
RETURN;
END;

UPDATE enrollments SET score = p_score, grade = v_grade WHERE enrollment_id = p_enrollment_id;

log_action(reg_constants_pkg.c_action_score, v_student_id, v_course_id,
'Score saved: ' || p_score || ' (' || v_grade || ')');
g_saved_score_cnt := g_saved_score_cnt + 1;
p_message := 'Score saved: ' || p_score || ' (' || v_grade || ')';
END record_score;

PROCEDURE recalculate_gpa(p_student_id IN NUMBER, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER) IS
v_avg NUMBER;
v_count NUMBER;
BEGIN
SELECT gpa INTO p_old_gpa
FROM students
WHERE student_id = p_student_id;

SELECT COUNT(*) INTO v_count FROM enrollments WHERE student_id = p_student_id AND score IS NOT NULL;
IF v_count = 0 THEN
p_new_gpa := p_old_gpa;
RETURN;
END IF;

SELECT AVG(score) INTO v_avg FROM enrollments WHERE student_id = p_student_id AND score IS NOT NULL;
p_new_gpa := ROUND(LEAST(v_avg / reg_constants_pkg.c_gpa_divisor, reg_constants_pkg.c_gpa_max), 2);
IF p_old_gpa <> p_new_gpa THEN
UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;
log_action(reg_constants_pkg.c_action_gpa_update, p_student_id, NULL,
'Old GPA: ' || p_old_gpa || ', New GPA: ' || p_new_gpa);
g_gpa_update_cnt := g_gpa_update_cnt + 1;
END IF;
EXCEPTION
WHEN NO_DATA_FOUND THEN
p_old_gpa := NULL;
p_new_gpa := NULL;
END recalculate_gpa;

PROCEDURE print_session_summary IS
BEGIN
DBMS_OUTPUT.PUT_LINE('====================================================================');
DBMS_OUTPUT.PUT_LINE('                  REGISTRAR SESSION SUMMARY                         ');
DBMS_OUTPUT.PUT_LINE('Session Started At : ' || TO_CHAR(g_session_start, 'YYYY-MM-DD HH24:MI:SS'));
DBMS_OUTPUT.PUT_LINE('Active Semester    : ' || g_current_semester);
DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');
DBMS_OUTPUT.PUT_LINE('Students Enrolled  : ' || g_enrolled_count);
DBMS_OUTPUT.PUT_LINE('Enrollments Rejected: ' || g_rejected_count);
DBMS_OUTPUT.PUT_LINE('Scores Saved       : ' || g_saved_score_cnt);
DBMS_OUTPUT.PUT_LINE('Scores Rejected    : ' || g_rej_score_cnt);
DBMS_OUTPUT.PUT_LINE('GPA Updates        : ' || g_gpa_update_cnt);
DBMS_OUTPUT.PUT_LINE('====================================================================');
END print_session_summary;

PROCEDURE reset_session IS
BEGIN
g_enrolled_count := 0;
g_rejected_count := 0;
g_saved_score_cnt := 0;
g_rej_score_cnt := 0;
g_gpa_update_cnt := 0;
DBMS_OUTPUT.PUT_LINE('Session counters have been reset to zero.');
END reset_session;

BEGIN
-- Initialization Section (runs once when package is first loaded into session memory)
g_session_start := SYSTIMESTAMP;
    
-- Read current semester from courses table (or default)
BEGIN
SELECT NVL(MAX(semester), '2026-1') INTO g_current_semester FROM courses;
EXCEPTION
WHEN OTHERS THEN
g_current_semester := '2026-1';
END;
DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_current_semester);
END registrar_pkg;
/